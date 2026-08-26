import Service from '@ember/service';
import Evented from '@ember/object/evented';
import { COLUMN_CUSTOMIZER_EVENTS } from 'freshservice/constants/module-view';

export default class ColumnCustomizerService extends Service.extend(Evented) {
    setDataInit() {
        this.trigger(COLUMN_CUSTOMIZER_EVENTS.DATA_INIT);
    }

    refreshColumnCustomizerData(headers) {
        this.trigger(COLUMN_CUSTOMIZER_EVENTS.REFRESH_DATA, headers);
    }

    closeColumnCustomizer() {
        this.trigger(COLUMN_CUSTOMIZER_EVENTS.CLOSE);
    }

    onColumnRemoved(header) {
        this.trigger(COLUMN_CUSTOMIZER_EVENTS.COL_REMOVED, header);
    }

    onDestroy() {
        this.trigger(COLUMN_CUSTOMIZER_EVENTS.DESTROY);
    }
}
