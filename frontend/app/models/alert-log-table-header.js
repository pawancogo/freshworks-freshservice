import TableHeader from 'freshservice/models/table-header';
import { collectionAction } from 'ember-api-actions';

export default class AlertLogTableHeaderModel extends TableHeader {
  saveColPreference = collectionAction({
    path: '',
    type: 'put',
  });
}
