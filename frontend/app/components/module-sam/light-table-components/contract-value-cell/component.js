import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { softwareContractTypeId, MANAGED } from 'freshservice/constants/sam/sam-constants';
import {inject as service} from '@ember/service';
import { isPresent } from '@ember/utils';

export default class ContractValueCell extends Component {

	softwareContractTypeId;
	@tracked model = this.args.row.content;
	@service currentAccount;
	@service currentUser;

	get contractUrl(){
		let vendorId = this.model.manufacturer ? `&vendor_id=${this.model.manufacturer.id}` : '';
		let appId = `&app_id=${this.model.id}`;
		return `/cmdb/contracts/new?contract_type_id=${softwareContractTypeId + vendorId + appId}`;
	}
	get isManaged() {
		return this.model && (this.model.status === MANAGED);
	}
	get isValuePresent () {
		return isPresent(this.args.value);
	}
	get manageContractsPremission(){
		return this.currentUser.hasAbility('manage_contracts');
	}

}
