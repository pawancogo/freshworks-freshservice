import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { LIST_ITEMS_PER_PAGE } from 'freshservice/constants/services/common'

export default class ModuleAmsServicesPotentialServicesListComponent extends Component {
	perPageRecords = LIST_ITEMS_PER_PAGE;

	@reads('args.meta.total_items') totalCount;
}