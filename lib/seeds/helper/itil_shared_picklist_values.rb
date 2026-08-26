# frozen_string_literal: true
module Seeds
  module Helper
    module ItilSharedPicklistValues

      def it_ws_picklist_values
        [
          {
            shareable_id: current_account.id,
            shareable_type: 'Account',
            value: 'Hardware',
            choices: [
              {
                'label' => 'Computer',
                'position' => 0,
                'nested_options' => [
                  { 'label' => 'Mac', 'position' => 0 },
                  { 'label' => 'PC', 'position' => 1 }
                ]
              },
              { 'label' => 'Printer', 'position' => 1, 'nested_options' => [] },
              { 'label' => 'Phone', 'position' => 2, 'nested_options' => [] },
              {
                'label' => 'Peripherals',
                'position' => 3,
                'nested_options' => [
                  { 'label' => 'Router', 'position' => 0 },
                  { 'label' => 'Switch', 'position' => 1 },
                  { 'label' => 'Access point', 'position' => 2 }
                ]
              }
            ]
          },
          {
            shareable_id: current_account.id,
            shareable_type: 'Account',
            value: 'Software',
            choices: [
              { 'label' => 'MS Office', 'position' => 0, 'nested_options' => [] },
              { 'label' => 'Adobe Reader', 'position' => 1, 'nested_options' => [] },
              { 'label' => 'Windows', 'position' => 2, 'nested_options' => [] },
              { 'label' => 'Chrome', 'position' => 3, 'nested_options' => [] }
            ]
          },
          {
            shareable_id: current_account.id,
            shareable_type: 'Account',
            value: 'Network',
            choices: [
              { 'label' => 'Access', 'position' => 0, 'nested_options' => [] },
              { 'label' => 'Connectivity', 'position' => 1, 'nested_options' => [] }
            ]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Other' }
        ]
      end

      def hr_ws_picklist_values
        [
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Employee Benefits',
            choices: [{ "label" => "Health Insurance", "position" => 0, "nested_options" => [] },
                      { "label" => "Life Insurance", "position" => 1, "nested_options" => [] },
                      { "label" => "Retirement", "position" => 2, "nested_options" => [] },
                      { "label" => "Tuition Reimbursement", "position" => 3, "nested_options" => [] },
                      { "label" => "Financial Assistance", "position" => 4, "nested_options" => [] },
                      { "label" => "Relocation Assistance", "position" => 5, "nested_options" => [] }
            ]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Employee Records and Documents',
            choices: [{ "label" => "Verification Letter", "position" => 0, "nested_options" => [] },
                      { "label" => "Visa", "position" => 1, "nested_options" => [] }
            ]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Employee Onboarding/Offboarding',
            choices: [
              { "label" => "Onboarding", "position" => 0, "nested_options" => [] },
              { "label" => "Offboarding", "position" => 1, "nested_options" => [] },
              { "label" => "Termination", "position" => 2, "nested_options" => [] }
            ]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Talent Management',
            choices: [
              { "label" => "New role", "position" => 0, "nested_options" => [] },
              { "label" => "Hiring request", "position" => 1, "nested_options" => [] },
              { "label" => "Internal Transfer", "position" => 2, "nested_options" => [] }
            ]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Employee Relations',
            choices: [{ "label" => "Harrasment", "position" => 0, "nested_options" => [] }]
          }
        ]
      end

      def legal_ws_picklist_values
        [
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Legal Document Creation',
            choices: [{ "label" => "MOU", "position" => 0, "nested_options" => [] },
                      { "label" => "NDA", "position" => 1, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Legal Review - Vendor Documents',
            choices: [{ "label" => "NDA", "position" => 0, "nested_options" => [] },
                      { "label" => "POC", "position" => 1, "nested_options" => [] },
                      { "label" => "EULA", "position" => 2, "nested_options" => [] },
                      { "label" => "SOW", "position" => 0, "nested_options" => [] },
                      { "label" => "MSA", "position" => 1, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Legal Review - Customer Documents',
            choices: [{ "label" => "NDA", "position" => 0, "nested_options" => [] },
                      { "label" => "POC", "position" => 1, "nested_options" => [] },
                      { "label" => "EULA", "position" => 2, "nested_options" => [] },
                      { "label" => "SOW", "position" => 0, "nested_options" => [] },
                      { "label" => "MSA", "position" => 1, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Vendor Document Review',
            choices: [{ "label" => "NDA", "position" => 0, "nested_options" => [] },
                      { "label" => "POC", "position" => 1, "nested_options" => [] },
                      { "label" => "EULA", "position" => 2, "nested_options" => [] },
                      { "label" => "SOW", "position" => 3, "nested_options" => [] }]
          }
        ]
      end

      def facilities_ws_picklist_values
        [
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Workplace Access and Security',
            choices: [{ "label" => "Access badge", "position" => 0, "nested_options" => [] },
                      { "label" => "Biometric system", "position" => 1, "nested_options" => [] },
                      { "label" => "Surveillance system", "position" => 2, "nested_options" => [] },
                      { "label" => "Alarms", "position" => 3, "nested_options" => [] },
                      { "label" => "Lighting in parking lots", "position" => 4, "nested_options" => [] },
                      { "label" => "After-hours access", "position" => 5, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Travel',
            choices: [{ "label" => "Accomodation", "position" => 0, "nested_options" => [] },
                      { "label" => "Flight Booking", "position" => 1, "nested_options" => [] },
                      { "label" => "Car rental", "position" => 2, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Building and Grounds Maintenance',
            choices: [{ "label" => "Electrical", "position" => 0, "nested_options" => [] },
                      { "label" => "Plumbing", "position" => 1, "nested_options" => [] },
                      { "label" => "HVAC", "position" => 2, "nested_options" => [] },
                      { "label" => "Furniture", "position" => 3, "nested_options" => [] },
                      { "label" => "Equipment", "position" => 4, "nested_options" => [] },
                      { "label" => "Painting", "position" => 5, "nested_options" => [] },
                      { "label" => "Landscaping", "position" => 6, "nested_options" => [] },
                      { "label" => "Pest Control", "position" => 7, "nested_options" => [] },
                      { "label" => "Cleaning", "position" => 8, "nested_options" => [] }]
          }
        ]
      end

      def finance_ws_picklist_values
        [
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Payroll',
            choices: [{ "label" => "Setup", "position" => 0, "nested_options" => [] },
                      { "label" => "Payslip", "position" => 1, "nested_options" => [] },
                      { "label" => "Salary", "position" => 2, "nested_options" => [] },
                      { "label" => "Bonus", "position" => 3, "nested_options" => [] },
                      { "label" => "Overtime", "position" => 4, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Vendor Payment',
            choices: [{ "label" => "New registration", "position" => 0, "nested_options" => [] },
                      { "label" => "Modify details", "position" => 1, "nested_options" => [] },
                      { "label" => "Payment issues", "position" => 2, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Customer Payment',
            choices: [{ "label" => "Refund", "position" => 0, "nested_options" => [] },
                      { "label" => "Credit Note", "position" => 1, "nested_options" => [] },
                      { "label" => "Invoice issues", "position" => 2, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Reimbursements and Advances',
            choices: [{ "label" => "Business Expenses", "position" => 0, "nested_options" => [] },
                      { "label" => "Corporate Credit Card", "position" => 1, "nested_options" => [] },
                      { "label" => "Cash Advance", "position" => 2, "nested_options" => [] }]
          },
        ]
      end

      def all_purpose_ws_picklist_values
        [
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Office Applications',
            choices: [{ "label" => "HR", "position" => 0, "nested_options" => [{ "label" => "Oracle", "position" => 0 },
                                                                               { "label" => "SmartRecruiter", "position" => 1 }] },
                      { "label" => "Design", "position" => 1, "nested_options" => [{ "label" => "Photoshop", "position" => 0 },
                                                                                   { "label" => "Creative Cloud", "position" => 1 },
                                                                                   { "label" => "Canva", "position" => 2 }] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Office Furniture',
            choices: [{ "label" => "Cabinet", "position" => 0, "nested_options" => [] },
                      { "label" => "Desk", "position" => 1, "nested_options" => [] },
                      { "label" => "Chair", "position" => 2, "nested_options" => [] }]
          },
          { shareable_id: current_account.id, shareable_type: 'Account', value: 'Office Equipment',
            choices: [{ "label" => "Laptop", "position" => 0, "nested_options" => [] },
                      { "label" => "Printer", "position" => 1, "nested_options" => [] },
                      { "label" => "Desktop", "position" => 2, "nested_options" => [] }]
          },
        ]
      end

      def seed_catalog_workspace_data(workspace_ids)
        return if current_workspace.cloned_workspace?
        return unless workspace_ids.include?(current_workspace.display_id)

        if ::Account.current.esm_cloud_type?
          template_type = ::Workspace::TEMPLATE_TYPE_BY_ID[current_workspace.template_type]
          return if template_type.in?([:global, :blank_template])

          shared_picklist_data = public_send("#{template_type}_ws_picklist_values")
        else
          shared_picklist_data = it_ws_picklist_values + all_purpose_ws_picklist_values + hr_ws_picklist_values + facilities_ws_picklist_values + legal_ws_picklist_values + finance_ws_picklist_values
        end

        i = 0
        Itil::SharedPicklistValue.seed_many(:account_id, :value, true,
                                            shared_picklist_data.map do |f|
                                              field_hash = {
                                                account_id: current_account.id,
                                                shareable_id: f[:shareable_id],
                                                shareable_type: f[:shareable_type],
                                                position: i + 1,
                                                value: f[:value],
                                                field_type: 1,
                                                choices: f[:choices] || []
                                              }
                                              i += 1
                                              field_hash
                                            end
        )
      end
    end
  end
end
