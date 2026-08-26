import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { MIN_WIP_LIMIT, MAX_WIP_LIMIT } from 'freshservice/constants/board/common';

export default class ModuleKanbanBoardColumnLimitModalComponent extends Component {
	@service intl;

	minLimit = MIN_WIP_LIMIT;
	maxLimit = MAX_WIP_LIMIT;

	initialWipLimit = this._findWipLimitNo(this.args.boardData.wipLimit);
	
	@tracked wipLimitNo = this.initialWipLimit;

	_findWipLimitNo(wipLimitArray) {
		return wipLimitArray.find(item => item.column_id === this.args.column.id)?.limit;
	}

	get limitErrorMessage() {
		if(this.wipLimitNo >=100){
			return this.intl.t('fs.kanban_board.col_limit.max_limit_validation');
		} else if(this.wipLimitNo != '' && this.wipLimitNo <= 0){
			return this.intl.t('fs.kanban_board.col_limit.min_limit_validation');
		} 
		return '';
	}

	get isLimitValid() {
		return !this.limitErrorMessage;
	}

	get disableSaveButton() {
		return !this.isLimitValid || (this.initialWipLimit == undefined && this.wipLimitNo == '') || (this.wipLimitNo == this.initialWipLimit);
	}
}
