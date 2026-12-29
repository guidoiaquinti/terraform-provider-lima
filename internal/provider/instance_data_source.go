// Copyright 2026 Guido Iaquinti
// SPDX-License-Identifier: Apache-2.0

package provider

import (
	"context"
	"fmt"
	"maps"

	"github.com/hashicorp/terraform-plugin-framework-timeouts/datasource/timeouts"
	"github.com/hashicorp/terraform-plugin-framework/datasource"
	"github.com/hashicorp/terraform-plugin-framework/datasource/schema"
	"github.com/hashicorp/terraform-plugin-framework/schema/validator"

	"github.com/guidoiaquinti/terraform-provider-lima/internal/lima"
)

var (
	_ datasource.DataSource              = (*instanceDataSource)(nil)
	_ datasource.DataSourceWithConfigure = (*instanceDataSource)(nil)
)

type instanceDataSource struct {
	data *providerData
}

// NewInstanceDataSource returns the lima_instance data source.
func NewInstanceDataSource() datasource.DataSource { return &instanceDataSource{} }

func (d *instanceDataSource) Metadata(_ context.Context, req datasource.MetadataRequest, resp *datasource.MetadataResponse) {
	resp.TypeName = req.ProviderTypeName + "_instance"
}

func (d *instanceDataSource) Configure(_ context.Context, req datasource.ConfigureRequest, resp *datasource.ConfigureResponse) {
	d.data = providerDataFrom(req.ProviderData, &resp.Diagnostics)
}

func (d *instanceDataSource) Schema(ctx context.Context, _ datasource.SchemaRequest, resp *datasource.SchemaResponse) {
	resp.Schema = schema.Schema{
		MarkdownDescription: "Reads an existing VM by its full Lima name.",
		Attributes: instanceLookupAttributes(ctx, map[string]schema.Attribute{
			"name": schema.StringAttribute{
				Required:            true,
				MarkdownDescription: "Full name from `limactl list`. The provider adds no prefix.",
				Validators:          []validator.String{InstanceName()},
			},
			"timeouts": timeouts.AttributesWithOpts(ctx, timeouts.Opts{
				ReadDescription: "Time limit for inspecting the VM. Defaults to 2m unless default_timeout is set.",
			}),
		}),
	}
}

func (d *instanceDataSource) Read(ctx context.Context, req datasource.ReadRequest, resp *datasource.ReadResponse) {
	var config instanceDataSourceModel
	resp.Diagnostics.Append(req.Config.Get(ctx, &config)...)
	if resp.Diagnostics.HasError() || d.data == nil {
		return
	}

	timeout, diags := config.Timeouts.Read(ctx, d.data.timeout(lima.DefaultTimeouts.Read))
	resp.Diagnostics.Append(diags...)
	if resp.Diagnostics.HasError() {
		return
	}
	ctx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()

	name := config.Name.ValueString()

	// The data source reads through the client rather than the Service: no
	// locking is needed for an operation that cannot mutate anything.
	inst, err := d.data.Client.Inspect(ctx, name)
	if err != nil {
		if lima.IsNotFound(err) {
			resp.Diagnostics.AddError(
				fmt.Sprintf("Lima instance %q not found", name),
				fmt.Sprintf("No instance named %q exists in %s.\n\n"+
					"List the available instances with:\n\n    limactl list\n\n"+
					"Note that this data source takes the real Lima instance name; the provider's "+
					"name_prefix is not applied to it.",
					name, homeLabel(d.data)))
			return
		}
		resp.Diagnostics.AddError(
			fmt.Sprintf("Unable to read Lima instance %q", name),
			formatCommandError(err))
		return
	}

	config.applyInstance(inst, d.data.Version.String())
	resp.Diagnostics.Append(resp.State.Set(ctx, &config)...)
}

// instanceObservedAttributes returns the read-only attributes describing one
// Lima instance.
//
// Shared by the lima_instance and lima_instances data sources. Both present the
// same view of an instance, and writing the list twice is how the two would
// quietly diverge — TestInstanceDataSourcesAgreeOnAttributes pins that they do
// not.
func instanceObservedAttributes() map[string]schema.Attribute {
	return map[string]schema.Attribute{
		// Computed here because an entry in a list is an observation. The
		// single-instance data source overrides it to Required, where it is the
		// lookup argument instead.
		"name": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Full name from `limactl list`.",
		},
		// There is deliberately no `id`. Lima exposes no object identifier of its
		// own — `limactl list --list-fields` has none — so an `id` here could only
		// repeat `name`, which is Lima's actual primary key.
		"status": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Normalised status, one of " + statusVocabulary() + ". Unrecognised values map to `unknown`.",
		},
		"raw_status": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Original Lima status, such as `Running`.",
		},
		"arch": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Machine architecture, for example `aarch64`.",
		},
		"vm_type": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "VM backend, for example `vz` or `qemu`.",
		},
		"cpus": schema.Int64Attribute{
			Computed:            true,
			MarkdownDescription: "Number of virtual CPUs.",
		},
		"memory": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Memory size in IEC notation, for example `4GiB`.",
		},
		"disk": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Primary disk size in IEC notation, for example `100GiB`.",
		},
		"ssh_address": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "SSH address. Last known address when stopped.",
		},
		"ssh_port": schema.Int64Attribute{
			Computed:            true,
			MarkdownDescription: "Forwarded SSH port. Last known port when stopped.",
		},
		"ssh_user": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "SSH login name in the guest.",
		},
		"ssh_config": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Lima-generated SSH config path. No private key is exposed.",
		},
		"hostname": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Guest hostname, normally `lima-<name>`.",
		},
		"dir": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "The instance directory inside `LIMA_HOME`.",
		},
		"protected": schema.BoolAttribute{
			Computed:            true,
			MarkdownDescription: "Whether deletion protection is enabled.",
		},
		"lima_version": schema.StringAttribute{
			Computed:            true,
			MarkdownDescription: "Lima version recorded for this VM, falling back to the host version.",
		},
	}
}

// instanceLookupAttributes merges the observed attributes with the ones specific
// to a single-instance lookup.
func instanceLookupAttributes(_ context.Context, own map[string]schema.Attribute) map[string]schema.Attribute {
	attrs := instanceObservedAttributes()
	maps.Copy(attrs, own)
	return attrs
}
