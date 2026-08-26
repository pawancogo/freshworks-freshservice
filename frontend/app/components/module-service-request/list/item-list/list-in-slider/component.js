import Component from '@glimmer/component';

export default class ServiceItemsListListInSlider extends Component {
	items = this.args.items;

	//todo :[FS-FS-82073] this is a temporary filtering since search service doesnt yet support this use case. Need to remove once fixed from BE
	get srItems() {
		if(this.args.isAddChildSRRequest) {
			return this.items.filterBy('willCreateChild', false); //Filtering out bundle items which can create separate sr for child items
		}
		return this.items;
	}
}
