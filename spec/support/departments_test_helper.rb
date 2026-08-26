module DepartmentsTestHelper

  def department_index_pattern(department_array, private_api = false)
        department_list = []
        department_array.each do |department|
            department_list << department_pattern(department)[:department]
        end
        return { departments: department_list } unless private_api
        {
            departments: department_list,
            meta: {
                total_items: be_an(Integer).and(be >= 0),
                total_pages: be_an(Integer).and(be >= 1),
                current_page: be_an(Integer).and(be >= 1)
            }
        }
    end

    def department_pattern(department)
        custom_fields_hash = {}
        department.custom_field.each do |k, v| custom_fields_hash[k[3..-1]] = v end
        department_hash = {
            id: Integer,
            name: CGI.unescapeHTML(department.name),
            description: department.description.present? ? CGI.unescapeHTML(department.description) : department.description,
            custom_fields: custom_fields_hash,
            created_at: %r{^\d{4}[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d{2}:\d{2}:\d{2}([+-]\d{2}:\d{2}|Z)$},
            updated_at: %r{^\d{4}[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d{2}:\d{2}:\d{2}([+-]\d{2}:\d{2}|Z)$},
            workspace_id: department.workspace_id
        }

        if @account.itsm?
          department_hash.merge!(
            domains: department.department_domains.map(&:name),
            head_name: department.head_name,
            head_user_id: department.head_id,
            prime_user_id: department.prime_user_id,
            prime_user_name: department.prime_user_name
          )
        end
        { department: department_hash }
    end

    def department_head(department)
        head = department.head
        {
            head: {
                id:  head.id,
                name: head.name,
                email: head.email
            }
        }
    end

    def create_department_custom_field(options)
        custom_field = {
          label: options[:label],
          type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[options[:type].to_sym],
          default: false,
          name: "cf_#{options[:label].downcase.gsub(/\s/,'_')}",
          required: options[:required] || false,
          custom_field_choices_attributes: options[:custom_field_choices_attributes] || []
        }
        cf = @account.department_form_from_cache.create_field(custom_field)
        @account.clear_department_form_from_cache
        cf
    end
    
    def create_department(options = {})
      Itil::Department.create!({
        name: options[:name] || Faker::Lorem.characters(number: 15),
        description: options[:label] || Faker::Lorem.characters(number: 50),
        account_id: options[:account_id] || Account.current.id
      })
    end

    def create_itil_department(params ={})
        test_department = FactoryBot.build(:itil_department, account_id: params[:account_id] || @account.id)
        test_department.name = params[:name] || Faker::Lorem.characters(number: 30)
        test_department.domain_names = params[:domain_names] || ''
        test_department.save
        test_department.reload
    end
end