import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { action } from '@ember/object';

export default class CommunicationPreview extends Component {
	@service intl;
	@service flashMessages;
	@service fetch;

	@reads('args.source') source;
	@reads('args.communication') communication;
	@reads('args.communicationImportDetails') communicationImportDetails;

	@tracked previewTranscriptContent = '';

	transcripts = [];

	constructor() {
		super(...arguments);
		this.loadTranscript.perform();
	}
	/**
	 * Task to load the transcript text.
	 * It constructs the API URL, fetches the download URL, and then fetches the transcript text.
	 * Handles errors gracefully by displaying a flash message to the user.
	 */
	@(task(function* () {
		try {
			const transcriptApiURL = this.getTranscriptsApiUrl();
			this.transcripts = yield this.fetchTranscriptsFileDetails(
				transcriptApiURL
			);
			const previewTranscript = this.transcripts.reduce(
				(largestTranscriptFileDetail, transcriptFileDetail) =>
					largestTranscriptFileDetail.size > transcriptFileDetail.size
						? largestTranscriptFileDetail
						: transcriptFileDetail
			);
			this.previewTranscriptContent = yield this.fetchTranscript(
				previewTranscript?.attachment_url
			);
		} catch (error) {
			let message;
			switch (error?.type) {
				case 'get_communications_failed':
					message = this.intl.t(
						this.communicationImportDetails.communicationDetailsFailed
					);
					break;
				case 'communication_preview_failed':
					message = this.intl.t(
						this.communicationImportDetails.communicationPreviewFailed
					);
					break;
				default:
					message = this.intl.t('fs.errors.something_went_wrong');
			}
			this.flashMessages.danger(message);
		}
	}).restartable())
	loadTranscript;

	/**
	 * Constructs the API URL for fetching the transcript download link.
	 * Uses the `source` and `communication` arguments to dynamically build the URL.
	 * @returns {string} The constructed API URL.
	 */
	getTranscriptsApiUrl() {
		const sourceId = this.source.id;
		const sourceType = this.source.constructor.modelName;
		const pluralizedSourceType = pluralize(sourceType);
		return `${pluralizedSourceType}/${sourceId}/communications/zoom/${this.communication.id}/attachments?type=transcript`;
	}

	/**
	 * Fetches the pre-signed download URL for the transcript.
	 * Throws an error if the response does not contain the expected `pre_signed_url`.
	 * @param {string} apiUrl - The API URL to fetch the download URL.
	 * @returns {string} The pre-signed download URL.
	 * @throws {Error} If the response does not contain a valid download URL.
	 */
	async fetchTranscriptsFileDetails(apiUrl) {
		try {
			const response = await this.fetch.request(apiUrl);
			if (!response?.attachments) {
				throw new Error(
					this.intl.t(
						this.communicationImportDetails.communicationDetailsFailed
					)
				);
			}
			return response.attachments;
		} catch (error) {
			error.type = 'get_communications_failed';
			throw error;
		}
	}

	/**
	 * Fetches the transcript text from the pre-signed download URL.
	 * Sends a `Range` header to limit the size of the response.
	 * Throws an error if the response is not successful.
	 * @param {string} transcriptUrl - The pre-signed download URL.
	 * @returns {string} The transcript text with the `WEBVTT` header removed.
	 * @throws {Error} If the response is not successful.
	 */
	async fetchTranscript(transcriptUrl) {
		const BYTE_RANGE = '0-5999';
		try {
			const response = await fetch(transcriptUrl, {
				headers: { Range: `bytes=${BYTE_RANGE}` },
			});

			if (!response.ok) {
				throw Object.assign(new Error(), {
					type: 'communication_preview_failed',
				});
			}

			const text = await response.text();
			return text.replace(/^WEBVTT\r?\n?/, '');
		} catch (error) {
			if (!error.type) {
				error.type = 'communication_preview_failed';
			}
			throw error;
		}
	}

	/**
	 * Action to download the transcripts.
	 * It fetches the transcript file details and initiates a download for each file.
	 * If an error occurs, it displays a flash message to the user.
	 */
	@action
	downloadCommunications() {
		this.transcripts.forEach((transcriptFileDetail) => {
			const downloadUrl =
				transcriptFileDetail.canonical_path + '?download=true';
			if (downloadUrl) {
				const anchor = document.createElement('a');
				anchor.href = downloadUrl;
				anchor.target = '_blank';
				anchor.rel = 'noopener noreferrer';
				anchor.click();
			}
		});
	}
}
