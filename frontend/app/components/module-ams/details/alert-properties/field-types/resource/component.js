import Component from "@glimmer/component";
import { reads } from 'macro-decorators';
import { URLS } from "freshservice/constants/ams/common";

export default class ModuleAmsDetailsAlertPropertiesFieldTypesResourceComponent extends Component {
	@reads('args.model.resourceAssetId') resourceAssetId;

	get resourceAssetLink() {
		return `${URLS.ASSET}/${this.resourceAssetId}`;
	}
}
