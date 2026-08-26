# frozen_string_literal: true

require_relative '../../../spec_helper'
RSpec.describe ApiOlaPolicyValidation do
  before do
    validation_helper_params = File.read(Rails.root.join('spec/support/validation_helper_params.json'))
    @validation_helper_params = JSON.parse(validation_helper_params).with_indifferent_access
    common_setup
  end
  def common_setup
    Account.last.make_current
  end
  it "update with good name should work" do
    ola_validator = ApiOlaPolicyValidation.new({ :name => "new name" }, :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update with good description should work" do
    ola_validator = ApiOlaPolicyValidation.new({ :description => "new name" }, :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update with empty description should work" do
    ola_validator = ApiOlaPolicyValidation.new({ :description => "" }, :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update true active param should work" do
    ola_validator = ApiOlaPolicyValidation.new({ :active => true }, :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update false active param should work" do
    ola_validator = ApiOlaPolicyValidation.new({ :active => false }, :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with one level should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_ONE_LEVEL], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with two level should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_TWO_LEVELS], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with three level should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_THREE_LEVELS], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with min possible time should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_LOWEST_RESOLUTION_TIME], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with max possible time should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_HIGHEST_RESOLUTION_TIME], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with missing agent group should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_MISSING_AGENT_GROUP], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with missing agents should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_MISSING_AGENTS], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with empty agent group should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_EMPTY_AGENT_GROUP], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with empty agents should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_EMPTY_AGENTS], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with missing agents and groups should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_MISSING_AGENTS_AND_GROUPS], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with reporting manager self assigned agent id should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_REPORTING_MANAGER_SELF_ASSIGNED_AGENT_ID], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update escalation prams with all supported generic agent ids should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_ESCALATION_PARAMS_WITH_ALL_SUPPORTED_GENERIC_AGENT_IDS], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update ola target with 1 level should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_OLA_TARGET_WITH_1_LEVEL], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update ola target with lowest negative resolve within should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_OLA_TARGET_WITH_LOWEST_NEGATIVE_RESOLVE_WITHIN], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update ola target with highest positive resolve within should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_OLA_TARGET_WITH_HIGHEST_POSITIVE_RESOLVE_WITHIN], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update ola target with lowest negative resolution time unit should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_OLA_TARGET_WITH_LOWEST_NEGATIVE_RESOLUTION_TIME_UNIT], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update ola target with highest positive resolution time unit should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_OLA_TARGET_WITH_HIGHEST_POSITIVE_RESOLUTION_TIME_UNIT], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with all clause should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_WITH_ALL_CLAUSE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with any clause should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_WITH_ANY_CLAUSE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with ticket task value should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_WITH_TICKET_TASK_VALUE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions having checkbox field value should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_HAVING_CHECKBOX_FIELD], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with problem task value should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_WITH_PROBLEM_TASK_VALUE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with change task value should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_WITH_CHANGE_TASK_VALUE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with release task value should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_VALUE_WITH_RELEASE_TASK_VALUE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with subconditions with all clause should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_WITH_SUBCONDITIONS_WITH_ALL_CLAUSE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "subcondition data format" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_WITH_SUBCONDITIONS_WITH_NOT_ARRAY_ALL_CLAUSE], :update)
    expect(ola_validator.invalid?).to(eq(true))
  end
  it "update conditions with subconditions with any clause should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_WITH_SUBCONDITIONS_WITH_ANY_CLAUSE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update conditions with nested subconditions should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CONDITIONS_WITH_SUBCONDITIONS_WITH_ANY_CLAUSE], :update)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "create ola should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CREATE_OLA_PARAMS], :create)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "create ola without active params should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CREATE_OLA_PARAMS_WITHOUT_ACTIVE_PARAMS], :create)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "create ola without description params should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CREATE_OLA_PARAMS_WITHOUT_DESCRIPTION_PARAMS], :create)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "create ola with missing escalation params should work" do
    ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CREATE_OLA_PARAMS_WITH_MISSING_ESCALATION], :create)
    expect(ola_validator.valid?).to(eq(true))
  end
  it "update ola with missing escalation params should work" do
    ola_validator = ApiOlaPolicyValidation.new({ :escalation => nil }, :update, true)
    expect(ola_validator.valid?).to(eq(true))
  end

  context "negative" do
    it "update with bad name should not work" do
      ola_validator = ApiOlaPolicyValidation.new({ :name => 124 }, :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update with bad description should not work" do
      ola_validator = ApiOlaPolicyValidation.new({ :description => false }, :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update with empty name should not work" do
      ola_validator = ApiOlaPolicyValidation.new({ :name => "" }, :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update parent entity should not work" do
      ola_validator = ApiOlaPolicyValidation.new({ :parent_entity => "change" }, :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update bad active param should not work" do
      ola_validator = ApiOlaPolicyValidation.new({ :active => "test val" }, :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with four level should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:ESCALATION_PARAMS_WITH_EXTRA_LEVELS], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with duplicate level should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:ESCALATION_PARAMS_WITH_DUPLICATE_LEVELS], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with missing level should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:ESCALATION_PARAMS_WITH_MISSING_LEVELS], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with negative out of bound resolution time should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_NEGATIVE_OUT_OF_BOUND_RESOLUTION_TIME], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with positive out of bound resolution time should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_POSITIVE_OUT_OF_BOUND_RESOLUTION_TIME], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with invalid resolution time should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_INVALID_RESOLUTION_TIME], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with nil resolution time should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_NIL_RESOLUTION_TIME], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with invalid agents should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_INVALID_AGENTS], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with invalid agent id should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_INVALID_AGENT_ID], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with invalid agent group should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_INVALID_AGENT_GROUP], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update escalation prams with invalid agent group id should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_ESCALATION_PARAMS_WITH_INVALID_AGENT_GROUP_ID], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with more than 1 level should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_MORE_THAN_1_LEVEL], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with empty level should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_EMPTY_LEVEL], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with invalid data type should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_INVALID_DATA_TYPE], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with missing business hours type should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_MISSING_BUSINESS_HOURS], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with missing escalation enabled should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_MISSING_ESCALATION_ENABLED], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with missing resolve within should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_MISSING_RESOLVE_WITHIN], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with missing resolution time unit should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_MISSING_RESOLUTION_TIME_UNIT], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with invalid business hours should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_INVALID_BUSINESS_HOURS], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with invalid escalation enabled should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_INVALID_ESCALATION_ENABLED], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with negative out of bound resolve within should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_NEGATIVE_OUT_OF_BOUND_RESOLVE_WITHIN], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with positive out of bound resolve within should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_POSITIVE_OUT_OF_BOUND_RESOLVE_WITHIN], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with negative out of bound resolution time unit should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_NEGATIVE_OUT_OF_BOUND_RESOLUTION_TIME_UNIT], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update ola target with positive out of bound resolution time unit should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_OLA_TARGET_WITH_POSITIVE_OUT_OF_BOUND_RESOLUTION_TIME_UNIT], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with empty values should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_EMPTY_VALUES], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with missing name should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_MISSING_NAME], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with missing evaluate on should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_MISSING_EVALUATE_ON], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with missing operator should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_MISSING_OPERATOR], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with missing name in subcondition should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_MISSING_NAME_IN_SUBCONDITION], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with missing evaluate on in subcondition should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_MISSING_EVALUATE_ON_IN_SUBCONDITION], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "update conditions with missing operator in subcondition should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CONDITIONS_VALUE_WITH_MISSING_OPERATOR_IN_SUBCONDITION], :update)
      expect(ola_validator.valid?).to be_falsey
    end
    it "create ola with empty description params should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:GOOD_CREATE_OLA_PARAMS_WITH_EMPTY_DESCRIPTION_PARAMS], :create)
      expect(ola_validator.valid?).to(eq(true))
    end
    it "create ola with missing ola targets params should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CREATE_OLA_PARAMS_WITH_MISSING_OLA_TARGETS], :create)
      expect(ola_validator.valid?).to be_falsey
    end
    it "create ola with missing conditions params should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CREATE_OLA_PARAMS_WITH_MISSING_CONDITIONS], :create)
      expect(ola_validator.valid?).to be_falsey
    end
    it "create ola with missing name params should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CREATE_OLA_PARAMS_WITH_MISSING_NAME], :create)
      expect(ola_validator.valid?).to be_falsey
    end
    it "create ola with missing parent entity params should not work" do
      ola_validator = ApiOlaPolicyValidation.new(@validation_helper_params[:BAD_CREATE_OLA_PARAMS_WITH_MISSING_PARENT_ENTITY], :create)
      expect(ola_validator.valid?).to be_falsey
    end
  end
end
