import BaseController from 'freshservice/controllers/catalog/request-items/index';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspCatalogRequestItemsController extends BaseController {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get canRenderQuickActions() {
		return true;
	}
}
