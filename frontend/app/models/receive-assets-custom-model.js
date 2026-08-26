import EmberObject from "@ember/object";
import classic from "ember-classic-decorator";

@classic
export default class ReceiveAssetsCustomModel extends EmberObject {
	acquisition_date = "";
	asset_tag = "";
	asset_type_id = "";
	deleted = "";
	description = "";
	display_id = "";
	impact = "";
	location = "";
	name = "";
	status = "";
	usage_type = "";
}
