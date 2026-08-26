import classic from 'ember-classic-decorator';
import CategoryHeader from 'freshservice/components/module-solutions/category-list/category-header/component';

@classic
export default class MSPCategoryHeader extends CategoryHeader {
	canDragSortCategories = false;
}
