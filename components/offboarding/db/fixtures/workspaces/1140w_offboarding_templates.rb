# frozen_string_literal: true
account = Account.current
offb_tkt_groups = account.groups.where(name: ['Service Request Fulfillment Team']).pluck(:name, :id).to_h

template_data = [
  {
    name: '{{cf_employee_name}} - Employee Offboarding Request',
    template_data: {
      custom_data: {
        deletable: false,
        subject: '{{cf_employee_name}} - Employee Offboarding Request',
        group_id: offb_tkt_groups['Service Request Fulfillment Team']
      },
      field_data: {}
    },
    parent_template_id: 1
  },
  {
    name: 'Conduct exit interview',
    template_data: {
      custom_data: {
        deletable: true,
        subject: 'Conduct exit interview'
      },
      field_data: {}
    },
    nested_templates: [{
                         name: 'Reclaim Assets - {{Managed by Group}}',
                         template_data: {
                           custom_data: {
                             type: :asset,
                             deletable: false,
                             managed_by_groups: true,
                             subject: 'Reclaim Assets - {{Managed by Group}}'
                           },
                           status: '3',
                           field_data: {}
                         }
                       },
                       {
                         name: 'Revoke Software access - {{Software name}}',
                         template_data: {
                           custom_data: {
                             type: :software,
                             deletable: false,
                             subject: 'Revoke Software access - {{Software name}}'
                           },
                           status: '3',
                           field_data: {}
                         }
                       },
                       {
                         name: 'Revoke Software access - Unmanaged Software',
                         template_data: {
                           custom_data: {
                             type: :other_softwares,
                             deletable: false,
                             subject: 'Revoke Software access - Unmanaged Software'
                           },
                           status: '3',
                           field_data: {}
                         }
                       }

    ]
  },
  {
    name: 'Collect ID Card',
    template_data: {
      custom_data: {
        deletable: true,
        subject: 'Collect ID Card'
      },
      field_data: {}
    }
  },
  {
    name: 'Deactivate Email ID',
    template_data: {
      custom_data: {
        deletable: true,
        subject: 'Deactivate Email ID'
      },
      field_data: {}
    }
  },
  {
    name: 'Deactivate Security Access',
    template_data: {
      custom_data: {
        deletable: true,
        subject: 'Deactivate Security Access'
      },
      field_data: {}
    }
  },
  {
    name: 'Calculate full and final Amount',
    template_data: {
      custom_data: {
        deletable: true,
        subject: 'Calculate full and final Amount'
      },
      field_data: {}
    },
    nested_templates: [
      {
        name: 'Provide Relieving letter',
        template_data: {
          custom_data: {
            deletable: true,
            subject: 'Provide Relieving letter'
          },
          status: '3',
          field_data: {}
        }
      }
    ]
  }
].freeze

def self.build_template(temp_data, parent_template_id)
  template = Account.current.offboarding_templates.build(name: temp_data[:name])
  template.template_type = Offboarding::Template::PARENT_TEMPLATES[:offboarding]
  template.template_data = temp_data[:template_data]
  template.parent_template_id = temp_data[:parent_template_id] || parent_template_id
  template.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  template.save!
  template.reload
end

def self.create_nested_templates(templates_data, parent_template_id)
  templates_data.each do |temp_data|
    begin
      build_template(temp_data, parent_template_id)
    rescue => e
      NewRelic::Agent.notice_error(e, {description: "Error occurred while setting up Emp Onboarding template for ACC ID = #{Account.current.id}"})
    end
  end
end

# It's account level fixture and hence to ensure the fixture is seeded once, primary WS check is added here.
def self.primary_ws?
  Current.workspace_creation_seeding[:workspace_id].to_i == Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
end

if primary_ws? && account.features_included?(:offboarding) && account.employee_offboarding_form.present?
  template_data.each do |temp_data|
    begin
      template = build_template(temp_data, nil)
      create_nested_templates(temp_data[:nested_templates], template.id) if temp_data[:nested_templates].present?
    rescue => e
      NewRelic::Agent.notice_error(e, {description: "Error occurred while setting up Emp Onboarding template for ACC ID = #{account.id}"})
    end
  end
end
