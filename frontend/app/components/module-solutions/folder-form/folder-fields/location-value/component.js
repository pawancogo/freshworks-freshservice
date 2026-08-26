import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class FolderLocationValue extends Component {

	get folderValue() {
		return this.args.folderValue;
	}

	get shortenedFolderValue() {
		if(this.folderValue.length > 3) {
			return [this.folderValue[0], this.folderValue[1], '...', this.folderValue[this.folderValue.length - 1]].join(' > ');
		}
		return this.fullFolderValue;
	}

	get fullFolderValue() {
		return this.folderValue?.join(' > ');
	}

  @action
	showFolderLocationForm() {
   this.args.showHideHierarchyForm(true);
	}
}
