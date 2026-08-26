import AuthResponseHandlerAdapter from './auth-response-handler';
import { InvalidError } from '@ember-data/adapter/error';
import { pluralize } from 'ember-inflector';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class CommunicationAdapter extends AuthResponseHandlerAdapter {
	/**
	 * Helper method to extract and delete adapter options from the snapshot
	 * @param {object} snapshot
	 * @returns object
	 */
	_extractAdapterOptions(snapshot) {
		const { sourceId, sourceType, channelType } =
			snapshot?.adapterOptions || {};
		delete snapshot.adapterOptions;
		return { sourceId, sourceType, channelType };
	}

	/**
	 * Helper function to construct the base URL
	 * @param {Number} sourceId
	 * @param {String} sourceType
	 * @param {String} channelType
	 * @param {Number} id
	 * @param {Number} page
	 * @param {Number} perPage
	 * @returns baseUrl
	 */
	_buildBaseUrl(sourceId, sourceType, channelType = '', id = '') {
		const pluralizedSourceType = pluralize(sourceType);
		let url = `${this.host}/${pluralizedSourceType}/${sourceId}/communications`;
		if (id) {
			url += `/${id}`;
		}
		const params = new URLSearchParams();
		if (channelType) {
			params.append('channel_type', channelType);
		}
		if (params.toString()) {
			url += `?${params.toString()}`;
		}

		return url;
	}

	/**
	 * Construct the URL for the 'create' operation
	 * @param {*} modelName
	 * @param {object} snapshot
	 * @returns
	 */
	urlForCreateRecord(modelName, snapshot) {
		const { sourceId, sourceType } = this._extractAdapterOptions(snapshot);
		return this._buildBaseUrl(sourceId, sourceType);
	}

	/**
	 * Construct the URL for 'query' operation
	 * @param {object} query
	 * @returns
	 */
	urlForQuery(query) {
		const { channelType, sourceId, sourceType } =
			this._extractAdapterOptions(query);
		return this._buildBaseUrl(sourceId, sourceType, channelType);
	}

	/**
	 * Construct the URL for 'delete' operation
	 * @param {Number} id
	 * @param {*} modelName
	 * @param {object} snapshot
	 * @returns
	 */
	urlForDeleteRecord(id, modelName, snapshot) {
		const { channelType, sourceId, sourceType } =
			this._extractAdapterOptions(snapshot);
		return this._buildBaseUrl(sourceId, sourceType, channelType, id);
	}

	/**
	 *
	 * @param {*} status
	 * @param {*} headers
	 * @param {object} payload
	 * @returns
	 */
	handleResponse(status, headers, payload) {
		if (status === HTTP_STATUS_CODES.BadRequest) {
			return new InvalidError([
				{ ...payload.errors[0], status: HTTP_STATUS_CODES.BadRequest },
			]);
		}
		return super.handleResponse(...arguments, { isRedirectRequired: false });
	}
}
