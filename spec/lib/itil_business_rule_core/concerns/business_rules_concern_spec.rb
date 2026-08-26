# frozen_string_literal: true

require "rails_helper"

RSpec.describe ItilBusinessRuleCore::Concerns::BusinessRulesConcern, type: :controller do
  controller(ApplicationController) do
    include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

    validate_business_rules preprocessor: Class.new, only: [:create, :update, :quick_action], if: :br_enabled?

    def create
      render plain: "created", status: :created
    end

    def update
      render plain: "updated", status: :ok
    end

    def quick_action
      render plain: "quick_action", status: :ok
    end

    def index
      render plain: "index", status: :ok
    end

    private

    def cname
      :test_module
    end

    def ember_source?
      false
    end

    def br_enabled?
      true
    end

    def render_custom_errors(validator, is_params_validation)
      # Mock implementation for testing
    end

    def render_errors(errors)
      # Mock implementation for testing
    end
  end

  let(:validator) { instance_double(ItilBusinessRuleCore::Validator) }
  let(:processor) { instance_double(ItilBusinessRuleCore::BusinessRuleExecutionProcessor) }
  let(:validation_result) { instance_double(ItilBusinessRuleCore::ValidationResult) }
  let(:test_entity) { instance_double("BR Entity", workspace: test_workspace) }
  let(:test_workspace) { instance_double("Workspace", workspace_condition: 123) }
  let(:current_user) { instance_double("User", agent?: true) }

  before do
    account = instance_double("Account", id: 1)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:make_current).and_return(nil)

    allow(User).to receive(:current=) do |user|
      Thread.current[:current_user] = user
    end
    allow(User).to receive(:current).and_return(current_user)

    allow(controller).to receive(:current_user).and_return(current_user)
    allow(controller).to receive(:current_account).and_return(account)
    allow(controller).to receive(:@item).and_return(test_entity)
    controller.instance_variable_set(:@item, test_entity)

    allow(controller).to receive(:set_current_account).and_return(nil)
    allow(controller).to receive(:set_shard_for_payload).and_return(nil)
    allow(controller).to receive(:set_msg_id).and_return(nil)
    allow(controller).to receive(:select_shard).and_return(nil)
    allow(controller).to receive(:append_info_to_payload).and_return(nil)
    allow(controller).to receive(:is_native_mobile?).and_return(false)

    allow(ItilBusinessRuleCore::Validator).to receive(:new).and_return(validator)
    allow(ItilBusinessRuleCore::BusinessRuleExecutionProcessor).to receive(:new).and_return(processor)
    allow(processor).to receive(:execute).and_return(validation_result)
    allow(validation_result).to receive(:success?).and_return(true)
  end

  describe ".validate_business_rules" do
    it "sets preprocessor class" do
      expect(controller.class.br_preprocessor_class).to be_present
    end

    it "applies before_action with conditional" do
      callbacks = controller.class._process_action_callbacks
      validate_br_callback = callbacks.find { |c| c.filter == :validate_br }
      expect(validate_br_callback).to be_present
      expect(validate_br_callback.instance_variable_get(:@if)).to be_present
    end

    it "applies before_action only to specified actions" do
      callbacks = controller.class._process_action_callbacks
      validate_br_callback = callbacks.find { |c| c.filter == :validate_br }
      expect(validate_br_callback).to be_present
      only_options = validate_br_callback.instance_variable_get(:@only)
      expect(only_options).to match_array([:create, :update, :quick_action]) if only_options
    end

    context "when only option is provided" do
      it "sets before_opts[:only] when only option is provided" do
        captured_options = {}
        captured_options_ref = captured_options
        Class.new(ApplicationController) do
          include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

          define_singleton_method(:before_action) do |*args, **opts|
            captured_options_ref.merge!(opts)
            super(*args, **opts)
          end

          validate_business_rules preprocessor: Class.new, only: [:create, :update]

          def create
            render plain: "created", status: :created
          end

          def update
            render plain: "updated", status: :ok
          end

          def index
            render plain: "index", status: :ok
          end

          private

          def cname
            :test_module
          end
        end

        expect(captured_options[:only]).to match_array([:create, :update])
      end
    end

    context "when except option is provided" do
      it "sets before_opts[:except] when except option is provided" do
        captured_options = {}
        captured_options_ref = captured_options
        Class.new(ApplicationController) do
          include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

          define_singleton_method(:before_action) do |*args, **opts|
            captured_options_ref.merge!(opts)
            super(*args, **opts)
          end

          validate_business_rules preprocessor: Class.new, except: [:index, :show]

          def create
            render plain: "created", status: :created
          end

          def index
            render plain: "index", status: :ok
          end

          def show
            render plain: "show", status: :ok
          end

          private

          def cname
            :test_module
          end
        end

        expect(captured_options[:except]).to match_array([:index, :show])
      end
    end

    context "when if option is provided" do
      it "sets before_opts[:if] when if option is provided" do
        captured_options = {}
        captured_options_ref = captured_options
        Class.new(ApplicationController) do
          include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

          define_singleton_method(:before_action) do |*args, **opts|
            captured_options_ref.merge!(opts)
            super(*args, **opts)
          end

          validate_business_rules preprocessor: Class.new, if: :custom_condition?

          def create
            render plain: "created", status: :created
          end

          private

          def cname
            :test_module
          end

          def custom_condition?
            true
          end
        end

        expect(captured_options[:if]).to eq(:custom_condition?)
      end
    end

    context "when only option is not provided" do
      it "does not set before_opts[:only] when only option is not provided" do
        captured_options = {}
        captured_options_ref = captured_options
        Class.new(ApplicationController) do
          include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

          define_singleton_method(:before_action) do |*args, **opts|
            captured_options_ref.merge!(opts)
            super(*args, **opts)
          end

          validate_business_rules preprocessor: Class.new, if: :custom_condition?

          def create
            render plain: "created", status: :created
          end

          private

          def cname
            :test_module
          end

          def custom_condition?
            true
          end
        end

        expect(captured_options[:only]).to be_nil
      end
    end

    context "when except option is not provided" do
      it "does not set before_opts[:except] when except option is not provided" do
        captured_options = {}
        captured_options_ref = captured_options
        Class.new(ApplicationController) do
          include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

          define_singleton_method(:before_action) do |*args, **opts|
            captured_options_ref.merge!(opts)
            super(*args, **opts)
          end

          validate_business_rules preprocessor: Class.new, only: [:create], if: :custom_condition?

          def create
            render plain: "created", status: :created
          end

          private

          def cname
            :test_module
          end

          def custom_condition?
            true
          end
        end

        expect(captured_options[:except]).to be_nil
      end
    end

    context "when if option is not provided" do
      it "does not set before_opts[:if] when if option is not provided" do
        captured_options = {}
        captured_options_ref = captured_options
        Class.new(ApplicationController) do
          include ItilBusinessRuleCore::Concerns::BusinessRulesConcern

          define_singleton_method(:before_action) do |*args, **opts|
            captured_options_ref.merge!(opts)
            super(*args, **opts)
          end

          validate_business_rules preprocessor: Class.new, only: [:create]

          def create
            render plain: "created", status: :created
          end

          private

          def cname
            :test_module
          end
        end

        expect(captured_options[:if]).to be_nil
      end
    end
  end

  describe "class configuration" do
    it "sets preprocessor class" do
      expect(controller.class.br_preprocessor_class).to be_present
    end
  end

  describe "before_action" do
    it "adds validate_br as before_action" do
      callbacks = controller.class._process_action_callbacks.map(&:filter)
      expect(callbacks).to include(:validate_br)
    end
  end

  describe "private methods" do
    before do
      controller.instance_variable_set(:@item, test_entity)
      allow(controller).to receive(:action_name).and_return(:create)
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new(test_module: { field: "Test" }))
      allow(controller).to receive(:cname).and_return(:test_module)
      allow(controller).to receive(:ember_source?).and_return(false)
      allow(controller).to receive(:is_native_mobile?).and_return(false)
      allow(controller).to receive(:current_user).and_return(current_user)
    end

    describe "#br_validator" do
      it "creates validator with correct context and preprocessor" do
        expect(ItilBusinessRuleCore::Validator).to receive(:new).with(
          context: hash_including(
            entity: test_entity,
            module_type: :test_module,
            action: :create
          ),
          preprocessor_class: controller.class.br_preprocessor_class
        ).and_return(validator)

        controller.send(:br_validator)
      end

      it "memoizes the validator" do
        first_call = controller.send(:br_validator)
        second_call = controller.send(:br_validator)

        expect(first_call).to eq(second_call)
        expect(ItilBusinessRuleCore::Validator).to have_received(:new).once
      end
    end

    describe "#preprocessor_class" do
      it "returns configured preprocessor class" do
        expect(controller.send(:preprocessor_class)).to eq(controller.class.br_preprocessor_class)
      end

      context "when preprocessor class is not configured" do
        before do
          @_original_preprocessor = controller.class.br_preprocessor_class
          controller.class.br_preprocessor_class = nil
        end

        after do
          controller.class.br_preprocessor_class = @_original_preprocessor
        end

        it "raises an error" do
          expect { controller.send(:preprocessor_class) }.to raise_error("preprocessor_class not configured")
        end
      end
    end

    describe "#br_context" do
      it "builds correct business rule context" do
        context = controller.send(:br_context)

        expect(context).to include(
          entity: test_entity,
          current_user: current_user,
          workspace_id: 123,
          action: :create,
          module_type: :test_module,
          private_api: false,
          is_mobile: false
        )
        # params is ActionController::Parameters, so check its content
        expect(context[:params].to_h).to eq({ "field" => "Test" })
      end

      it "uses action_name converted to symbol" do
        allow(controller).to receive(:action_name).and_return("update")
        context = controller.send(:br_context)

        expect(context[:action]).to eq(:update)
      end

      it "uses ember_source? for private_api" do
        allow(controller).to receive(:ember_source?).and_return(true)
        context = controller.send(:br_context)

        expect(context[:private_api]).to be true
      end

      it "uses is_native_mobile? for is_mobile" do
        allow(controller).to receive(:is_native_mobile?).and_return(true)
        context = controller.send(:br_context)

        expect(context[:is_mobile]).to be true
      end
    end

    describe "ItilBusinessRuleCore::Validator#rule_filter with move_workspace_action" do
      let(:validator_context) do
        {
          entity: test_entity,
          params: { workspace_id: 32 },
          current_user: current_user,
          action: :move_ws,
          module_type: :problem,
          private_api: false,
          workspace_id: 123
        }
      end

      before do
        stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_ws, :move_workspace])
        allow(ItilBusinessRuleCore::Validator).to receive(:new).and_call_original
      end

      context 'when action is move_ws' do
        before do
          account = instance_double("Account", id: 1)
          allow(Account).to receive(:current).and_return(account)
          stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 1)
        end

        it 'sets filter_by_move_form_action to true in rule_filter' do
          validator = ItilBusinessRuleCore::Validator.new(
            context: validator_context,
            preprocessor_class: Class.new
          )

          rule_filter = validator.send(:rule_filter)

          expect(rule_filter[:filter_by_move_form_action]).to be true
        end

        it 'sets workspace_id to array with GLOBAL_WORKSPACE_DISPLAY_ID and target workspace' do
          validator = ItilBusinessRuleCore::Validator.new(
            context: validator_context,
            preprocessor_class: Class.new
          )

          rule_filter = validator.send(:rule_filter)

          expect(rule_filter[:workspace_id]).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, 123])
        end
      end

      context 'when action is not a move workspace action' do
        let(:update_context) { validator_context.merge(action: :update) }

        before do
          account = instance_double("Account", id: 1)
          allow(Account).to receive(:current).and_return(account)
        end

        it 'does not set filter_by_move_form_action in rule_filter' do
          validator = ItilBusinessRuleCore::Validator.new(
            context: update_context,
            preprocessor_class: Class.new
          )

          rule_filter = validator.send(:rule_filter)

          expect(rule_filter[:filter_by_move_form_action]).to be_nil
        end
      end
    end

    describe "#br_entity" do
      it "returns @item" do
        expect(controller.send(:br_entity)).to eq(test_entity)
      end
    end

    describe "#br_params" do
      it "returns duplicated params for cname" do
        params_hash = { test_module: { field: "Test", status: 1 } }
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(params_hash))
        allow(controller).to receive(:cname).and_return(:test_module)

        result = controller.send(:br_params)

        expect(result.to_h).to eq({ "field" => "Test", "status" => 1 })
        expect(result).not_to be(params_hash[:test_module]) # Should be a dup
      end
    end

    describe "#br_workspace_id" do
      context "when entity has workspace" do
        let(:workspace) { instance_double("Workspace", workspace_condition: 456) }

        before do
          allow(test_entity).to receive(:workspace).and_return(workspace)
        end

        it "returns workspace workspace_condition" do
          expect(controller.send(:br_workspace_id)).to eq(456)
        end
      end
    end

    describe "#br_module_type" do
      it "returns cname as symbol" do
        allow(controller).to receive(:cname).and_return(:test_module)
        expect(controller.send(:br_module_type)).to eq(:test_module)
      end
    end

    describe "#validator_class" do
      it "returns ItilBusinessRuleCore::Validator" do
        expect(controller.send(:validator_class)).to eq(ItilBusinessRuleCore::Validator)
      end
    end

    describe "#process_validation_result" do
      context "when result is not a ValidationResult" do
        let(:params_validator) { instance_double("ParamsValidator") }

        before do
          allow(controller).to receive(:render_custom_errors)
        end

        it "renders params validation errors" do
          controller.send(:process_validation_result, params_validator)
          expect(controller).to have_received(:render_custom_errors).with(params_validator, true)
        end
      end

      context "when result is a ValidationResult" do
        context "when validation succeeds" do
          before do
            allow(validation_result).to receive(:success?).and_return(true)
            allow(controller).to receive(:render_errors)
            allow(controller).to receive(:render)
          end

          it "does not render errors" do
            controller.send(:process_validation_result, validation_result)
            expect(controller).not_to have_received(:render_errors)
          end
        end

        context "when validation fails" do
          before do
            allow(validation_result).to receive(:success?).and_return(false)
            allow(validation_result).to receive(:formatted_errors).and_return(
              errors: [{ field: "name", message: "invalid" }],
              status: 400
            )
            allow(validation_result).to receive(:is_a?).with(ItilBusinessRuleCore::ValidationResult).and_return(true)
            allow(controller).to receive(:render_errors)
          end

          it "renders business rule errors" do
            controller.send(:process_validation_result, validation_result)
            expect(controller).to have_received(:render_errors)
          end
        end
      end
    end

    describe "#exclude_unmandated_fields?" do
      it "returns false by default" do
        expect(controller.send(:exclude_unmandated_fields?)).to be false
      end
    end

    describe "#post_exec_options" do
      before do
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            test_module: { field: "Test" },
            'br_validation_excludes' => 'token123'
          )
        )
      end

      it "returns execution options hash" do
        options = controller.send(:post_exec_options)

        expect(options).to include(
          br_validation_excludes: 'token123',
          exclude_unmandated_fields: false,
          br_field_mappings: {}
        )
      end

      it "uses exclude_unmandated_fields? value" do
        allow(controller).to receive(:exclude_unmandated_fields?).and_return(true)
        options = controller.send(:post_exec_options)

        expect(options[:exclude_unmandated_fields]).to be true
      end

      it "uses br_field_mappings value" do
        allow(controller).to receive(:br_field_mappings).and_return({ name: :subject })
        options = controller.send(:post_exec_options)

        expect(options[:br_field_mappings]).to eq({ name: :subject })
      end
    end

    describe "#br_field_mappings" do
      it "returns empty hash by default" do
        expect(controller.send(:br_field_mappings)).to eq({})
      end
    end

    describe "#params_validator" do
      it "returns nil by default" do
        expect(controller.send(:params_validator)).to be_nil
      end
    end

    describe "#br_error?" do
      it "returns true for ValidationResult instance" do
        result = instance_double(ItilBusinessRuleCore::ValidationResult)
        allow(result).to receive(:is_a?).with(ItilBusinessRuleCore::ValidationResult).and_return(true)
        expect(controller.send(:br_error?, result)).to be true
      end

      it "returns false for non-ValidationResult instance" do
        result = instance_double("ParamsValidator")
        allow(result).to receive(:is_a?).with(ItilBusinessRuleCore::ValidationResult).and_return(false)
        expect(controller.send(:br_error?, result)).to be false
      end
    end

    describe "#render_params_validation_errors" do
      let(:params_validator) { instance_double("ParamsValidator") }

      before do
        allow(controller).to receive(:render_custom_errors)
      end

      it "calls render_custom_errors with validator and true" do
        controller.send(:render_params_validation_errors, params_validator)
        expect(controller).to have_received(:render_custom_errors).with(params_validator, true)
      end
    end

    describe "#render_business_rule_errors" do
      let(:formatted_errors) do
        {
          errors: [{ field: "name", message: "invalid" }],
          status: 400
        }
      end

      before do
        allow(validation_result).to receive(:formatted_errors).and_return(formatted_errors)
      end

      context "when ember_source? is true" do
        before do
          allow(controller).to receive(:ember_source?).and_return(true)
          allow(controller).to receive(:render)
        end

        it "sets @response_data and renders /response" do
          controller.send(:render_business_rule_errors, validation_result)

          expect(controller.instance_variable_get(:@response_data)).to eq(formatted_errors)
          expect(controller).to have_received(:render).with("/response", status: 400)
        end
      end

      context "when ember_source? is false" do
        before do
          allow(controller).to receive(:ember_source?).and_return(false)
          allow(controller).to receive(:render_errors)
        end

        it "renders errors using render_errors" do
          controller.send(:render_business_rule_errors, validation_result)

          expect(controller).to have_received(:render_errors).with(formatted_errors[:errors])
        end
      end
    end
  end
end
