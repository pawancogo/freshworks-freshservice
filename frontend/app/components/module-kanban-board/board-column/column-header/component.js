import Component from '@glimmer/component';

import { MAX_COLUMN_COUNT_TO_SHOW } from 'freshservice/constants/board/common';

export default class ModuleKanbanBoardBoardColumnColumnHeaderComponent extends Component {

	get columnCountToDisplay() {
		return (this.args.columnCount > MAX_COLUMN_COUNT_TO_SHOW) ? `${MAX_COLUMN_COUNT_TO_SHOW}+` : this.args.columnCount;
	}
}
