import classic from 'ember-classic-decorator';

import CategoryList from 'freshservice/components/module-solutions/category-list/component';

@classic
export default class MSPCategoryList extends CategoryList {
	canDragSortCategories = false;
}
