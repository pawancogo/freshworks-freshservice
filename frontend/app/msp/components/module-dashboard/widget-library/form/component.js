import WidgetLibraryFormComponent from 'freshservice/components/module-dashboard/widget-library/form/component';
import { INCLUDED_MODULE_TYPE_DATA_IDS_FOR_MSP } from 'freshservice/constants/dashboard/widget-library';

export default class MspWidgetLibraryFormComponent extends WidgetLibraryFormComponent {
    get moduleTypeData() {
        const moduleTypeData = super.moduleTypeData;
        return moduleTypeData.filter(module => INCLUDED_MODULE_TYPE_DATA_IDS_FOR_MSP.includes(module.id));
    }
}
