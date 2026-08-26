import Component from '@glimmer/component';
import { cached } from '@glimmer/tracking';

export default class ModuleTicketsAttachmentsWidgetNameCellComponent extends Component {

	@cached
	get fileNameData() {
	  const name = this.args.row.name || '';	
	  const extIndex = name.lastIndexOf('.');
	  const hasExtension = extIndex !== -1;
	  const splitIndex = extIndex + 1;
	  return {
		nameWithoutExt: hasExtension ? name.slice(0, splitIndex) : name, // e.g., 'abc.' from 'abc.png'
		extension: hasExtension ? name.slice(splitIndex) : '' // e.g., 'pdf' from 'abc.pdf'
	  };
	}

	get fileName() {
	  return this.fileNameData.nameWithoutExt;
	}
  
	get fileType() {
	  return this.fileNameData.extension;
	}

}
