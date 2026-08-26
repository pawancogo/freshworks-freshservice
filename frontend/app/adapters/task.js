import ApplicationAdapter from './application';
import { InvalidError } from '@ember-data/adapter/error';

import { pluralize } from 'ember-inflector';

import { TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class TaskAdapter extends ApplicationAdapter {
    _getURIInfo(snapshot) {
        let moduleName = snapshot.adapterOptions.moduleName;
        return {
            entityId: snapshot.adapterOptions[`${moduleName}_id`],
            entity: pluralize(moduleName)
        }
    }

    urlForQuery(snapshot){
        const { entityId, entity } = this._getURIInfo(snapshot),
            isFromDashboard = snapshot.adapterOptions?.fromTaskDashboard;
        
        delete snapshot.adapterOptions;

        if(isFromDashboard) {
            // generic call instead of module specific call if tasks are queried from task dashboard
            return super.urlForQuery(...arguments);
        }

        return `${this.host}/${entity}/${entityId}/tasks`;
    }

    urlForFindRecord(subEntityId, modelName, snapshot ) {
        const { entityId, entity } = this._getURIInfo(snapshot);
        if(!snapshot.adapterOptions.restore) {
            return `${this.host}/${entity}/${entityId}/tasks/${subEntityId}`;
        } else {
            return `${this.host}/${entity}/${entityId}/tasks/${subEntityId}/restore`;
        }
    }

    urlForUpdateRecord(subEntityId, modelName, snapshot) {
        const { entityId, entity } = this._getURIInfo(snapshot);
        //constructs path for quick assign in workload edit form
        if (!snapshot.adapterOptions){
            const { taskableType, taskableDisplayId } = snapshot.record;
            return `${this.host}/${TASK_TYPE_MAPPING[taskableType]}/${taskableDisplayId}/tasks/${subEntityId}`
        } else if(!snapshot.adapterOptions.restore) {
            return `${this.host}/${entity}/${entityId}/tasks/${subEntityId}`;
        } else {
            return `${this.host}/${entity}/${entityId}/tasks/${subEntityId}/restore`;
        }
    }

    urlForCreateRecord(modelName, snapshot) {
        const { entityId, entity } = this._getURIInfo(snapshot);
        return `${this.host}/${entity}/${entityId}/tasks`;
    }

    handleResponse(status) {
        if (status === HTTP_STATUS_CODES.NotFound) {
            return new InvalidError([{ status: HTTP_STATUS_CODES.NotFound }]);
        }
        return super.handleResponse(...arguments);
    }
}
