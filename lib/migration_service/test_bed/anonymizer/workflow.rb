# frozen_string_literal: true

module MigrationService
  module TestBed
    module Anonymizer
      class Workflow
        include MigrationService::TestBed::Helper

        def initialize
          @anonmyized_mapper = {}
          @custom_anonmyzers = {}
        end

        def anonmyze(data)
          anonmyze_workflow(data)
          anonmyze_workflow(data[:child_workflow])
          data
        end

        def anonmyized_mapper_update(data)
          @anonmyized_mapper.merge!(data)
        end

        def custom_anonmyzers_update(data)
          @custom_anonmyzers.merge!(data)
        end

        def anonmyze_workflow(data)
          return if data.blank?

          data[:name] = Faker::Lorem.words.join("_")
          process_workflow_events(data)
        end

        private

        def process_workflow_events(data)
          data[:events].each do |event|
            event[:nodes].each do |node|
              process_workflow_node(node)
            end
          end
        end

        def process_workflow_node(node)
          if ::Workflow::WORKFLOW_CONSTANTS[:webrequest].include?(node[:wf_node])
            process_webrequest_node(node)
          elsif ::Workflow::WORKFLOW_CONSTANTS[:action].include?(node[:wf_node])
            process_action_node(node)
          elsif ::Workflow::WORKFLOW_CONSTANTS[:reader].include?(node[:wf_node])
            process_reader_node(node)
          elsif ::Workflow::WORKFLOW_CONSTANTS[:orchestration].include?(node[:wf_node])
            process_orchestration_node(node)
          end
        end

        def process_webrequest_node(node)
          node[:data] = {
            request_type: 1,
            url: 'https' + '://github' + '.com/',
            credential_id: '-1',
            title: 'test',
            credential_display_name: 'Inline Credential',
            authentication: {auth_type: 3},
            headers: {},
            test_params: {},
            label_id: '1'
          }
        end

        def process_action_node(node)
          node[:data][:actions].each do |action|
            process_action(action)
          end
          replace_emails(node[:data], 'fsautomation1@freshservice.com')
        end

        def process_action(action)
          if action[:name].eql?('trigger_webhook')
            action[:url] = Faker::Internet.url
          elsif action[:name].eql?('send_approval_mail')
            process_approval_mail_action(action)
          end
        end

        def process_approval_mail_action(action)
          if action[:value].is_a?(Array)
            if action[:value].first.is_a?(Hash)
              action[:value] = [{
                type: 'user_data',
                value: 'bhuvanesh_gopal_freshworks_com'
              }]
              action['meta'] = {}
            else
              action[:value] = ["bhuvanesh_gopal_freshworks_com"]
            end
          else
            action[:value] = "bhuvanesh_gopal_freshworks_com"
          end
        end

        def process_reader_node(node)
          node[:data][:all].each do |filter|
            next if filter.key?(:parent_value) && !filter[:value].is_a?(String)

            filter[:value] = shift_alpha(filter[:value])
          end
        end

        def process_orchestration_node(node)
          node[:data] = {
            name: 'trigger_app',
            value: 'getAUserByEmail',
            orch_configs: 'test',
            params: { 'email' => '{{ticket.id}}' },
            app_name: 'github_-_orch',
            label_id: '2',
            osr_config: {}
          }
        end

        def replace_emails(obj, replacement_email)
          case obj
          when Hash
            obj.each do |key, value|
              obj[key] = replace_emails(value, replacement_email)
            end
          when Array
            obj.map! { |value| replace_emails(value, replacement_email) }
          when String
            if obj.match?(/\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/i)
              replacement_email
            else
              obj
            end
          else
            obj
          end
        end
      end
    end
  end
end
