import Model, { attr } from "@ember-data/model";

export default class FormFieldModel extends Model {
	@attr("string") name;
	@attr("string") label;
	@attr("string") exportLabel; // temporary hack
	@attr("string") description;
	@attr("string") fieldType;
	@attr("string") labelForCustomers;
	@attr("string") content;
	@attr("string") helptext;
	@attr("string") placeholder;

	@attr("number") position;
	@attr("number") workspaceId;

	@attr("boolean") defaultField;
	@attr("boolean") required;
	@attr("boolean") dateOnly;
	@attr("boolean") requiredForClosure;
	@attr("boolean") requiredForAgents;
	@attr("boolean") customersCanEdit;
	@attr("boolean") requiredForCustomers;
	@attr("boolean") displayedToCustomers;
	@attr("boolean") displayedToAgents;
	@attr("boolean") belongsToSection;
	@attr("boolean") dateOnly;
	// There might be cases, deleted form fields being stale in DB.
	// Thus adding deleted here as fallback to avoid bug in FE model.
	@attr('boolean', { defaultValue: false, readOnly: true }) deleted;

	@attr("boolean") portalCc;
	@attr("string") portalCcTo;

	@attr() choices;
	@attr() fieldOptions;
	@attr() nestedFields;
	@attr() sections;
	@attr() lookupConfig;
}
