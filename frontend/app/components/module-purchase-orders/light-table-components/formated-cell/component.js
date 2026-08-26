import Component from '@glimmer/component';

import { reads } from '@ember/object/computed';


export default class FormatedCell extends Component {
	 @reads('args.row.content') rowData;
	 @reads('args.column') column;
    
	get separator() {
		if (this.rowData?.separator) {
			return this.rowData.separator;
		} else {
			return this.column.separator;
		}
	}
}
