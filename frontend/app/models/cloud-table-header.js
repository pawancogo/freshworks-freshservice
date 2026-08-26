import TableHeader from 'freshservice/models/table-header';
import { attr } from '@ember-data/model';

export default class AssetTableHeaderModel extends TableHeader {
    @attr('boolean') isSortRestricted;
}
