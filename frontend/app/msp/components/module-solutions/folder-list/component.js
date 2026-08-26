import classic from 'ember-classic-decorator';

import FolderList from 'freshservice/components/module-solutions/folder-list/component';

@classic
export default class MSPFolderList extends FolderList {
	canDragSortFolders = false;
}
