import TableHeaderSerializer from './table-header';

export default class AssetAssociationTableHeaderSerializer extends TableHeaderSerializer {
    normalize(typeClass, col) {
        if ( col.name === 'name' ) {
            col.fixed = true;
            col.frozen = true;
            col.disable_reorder = true;
        }
        col.key = col.name;
        col.name = col.type_field_id || col.name;
        col.id = col.name;
        col.selected = true;
        return super.normalize(typeClass, col);
    }
}
