import attr from 'ember-data/attr';
import { memberAction } from 'ember-api-actions';
import TableHeader from 'freshservice/models/table-header';

export default class AssetAssociationHeaderModel extends TableHeader {
	@attr('boolean') disableReorder;
	@attr('boolean') isNestedField;
    
    updateColumnConfigurations = memberAction({
		'type': 'PUT',
		'urlType': 'findAll'
	});
}
