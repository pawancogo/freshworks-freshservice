import Component from '@ember/component';
import svgJar from 'freshservice/helpers/svg-jar';
import AllyUtils from 'freshservice/utils/ally-utils';
import CloudFile from 'freshservice/models/cloud-file';
import injectScripts from 'freshservice/utils/inject-scripts';

import { A } from '@ember/array';
import { isPresent } from '@ember/utils';
import { task } from 'ember-concurrency';
import { debounce } from '@ember/runloop';
import { guidFor } from '@ember/object/internals';
import { inject as service } from '@ember/service';
import { getFileExtension } from 'freshservice/utils/common';
import { get, set, computed, setProperties } from '@ember/object';
import { setDiff, reads, union, sort, filter } from '@ember/object/computed';
import htmlEscape from 'freshservice/utils/html-escape';
import { getLastFileModifiedTime, translateSafeArgs } from 'freshservice/utils/attachment-utils';
import { getFileType } from 'freshservice/utils/file-preview-utils';

// constants
import {
	DEFAULT_FILE_SIZE_LIMIT,
	CLOUD_STORAGE_INTEGRATIONS,
	ALLOWED_APPS,
	GOOGLE_AUTH,
	GOOGLE_DRIVE_AUTH_URL,
	DRAG_DROP_EVENTS_DELAY,
	UNSUPPORTED_DATA_WARNINGS,
	ATTACHMENT_CAROUSEL_SUPPORTED_TYPES,
	ONEDRIVE_REDIRECT_URI,
	CLOUD_FILE_DOWNLOAD_URL,
	SUPPORTED_FILE_TYPES
} from 'freshservice/constants/attachments';
import { nonFormSchemaFields as brFieldStates } from 'freshservice/constants/business-rule-executor';
import { UNSUPPORTED_ATTACHMENT_FILE_TYPES } from 'freshservice/constants/support-article-urls';

export default Component.extend({
	store: service(),
	flashMessages: service(),
	fetch: service(),
	currentAccount: service(),
	intl: service(),
	classNames: ['attach-files', 'br-field'],
	inputId: 'attach_file',
	learnMoreUrl: UNSUPPORTED_ATTACHMENT_FILE_TYPES,
	sizeLimit: computed(function () {
		if (this.defaultFileSize) {
			return DEFAULT_FILE_SIZE_LIMIT;
		}
		return this.currentAccount.hasTempFeature('attachment_40mb_limit') ? DEFAULT_FILE_SIZE_LIMIT : 41943040;
	}),
	attachmentLimitInfo: computed(function () {
		if (this.defaultFileSize) {
			return 25;
		}
		return this.currentAccount.hasTempFeature('attachment_40mb_limit') ? 25 : 40;
	}),
	isModernUI: computed(function() {
		return window.mode === 'modern-ui';
	}),
	multiple: true,
	allowUpload: true,
	skipCloudApps: false,
	allowedAttachmentExts: reads('currentAccount.allowedAttachmentExts'),
	acceptType: computed('allowedAttachmentExts', function() {
		return this.allowedAttachmentExts?.join(',');
	}),
	fileModel: null,
	accessToken: null,
	cloudFiles: A([]),
	showAttachmentCount: false,
	showCustomFileTypeError: false,
	showIconOnly: false,
	allowDragAndDrop: false,
	overDropZone: false,
	hasUnsupportedFiles: false,
	hasFolder: false,
	dropUnsupportedContentWarning: '',
	extraInfo: true,
	filesList: union('cloudAttachments', 'validFilesList'),
	fieldState: brFieldStates.attachment_ids,
	attachmentListContainer: null,
	attachmentCarouselVisible: false,
	selectedAttachmentIndex: 0,
	enableFileTypeCheck: false,
	dropFilesMessage: '',
	attachFileText: computed(function () {
		return this.intl.t('fs.form.attachfile.title')
	}),
	
	allowDelete: computed('allowUpload', 'canDelete', function () {
		if (get(this, 'canDelete') == undefined) { //if canDelete is not passed
			return get(this, 'allowUpload')
		}
		else {
			return get(this, 'canDelete');
		}
	}),

	filesToUpload: A([]),
	invalidFiles: setDiff('allFiles', 'validFilesList'),
	filesExceedingMaxSize: setDiff('invalidFiles', 'inValidExtAttachments'),
	allFilesWithoutSort: union('cloudAttachments', 'localAttachments', 'sharedFilesList'),
	allFiles: sort('allFilesWithoutSort', function (a, b) {
		return a.attachedOn - b.attachedOn;
	}),

	files: computed('attachments.[]', 'cloudFiles.[]', function () {
		const allFiles = isPresent(this.cloudFiles) ? this.cloudFiles.concat(this.attachments) : this.attachments;
		return allFiles.sort((a, b) => {
			return a.createdAt > b.createdAt ? 1 : a.createdAt < b.createdAt ? -1 : 0
		});
	}),

  dragDropId: computed(function() {
    return guidFor({});
  }),

	cloudAttachments: computed('cloudFiles.[]', function () {
		return this.cloudFiles;
	}),
	localAttachments: computed('attachments.[]', function () {
		return this.attachments;
	}),

	sharedFilesList: computed('sharedAttachments.[]', function () {
		return this.sharedAttachments;
	}),
	validImageFilesList: filter('validFilesList', function(file) {
		if (file.provider) {
			return false;
		}
		return this.isSupportedFileTypeForCarousel(file);
	}),
	inValidExtAttachments: filter('allFiles', function (file) {
		return !this.isValidAttachmentExtFn(file);
	}),
	validFilesList: filter('allFiles', function (file, index) {
		let isValid;
		if (file instanceof CloudFile) {
			// For cloud files file size check is not needed
			isValid = true;
		} else {
			this._totalFileSize = this._totalFileSize || 0;
			const size = file.size;
			const attachmentLimit = get(this, 'sizeLimit');
			// total file size should not exceed maxFileSize
			if ((this._totalFileSize + size) > attachmentLimit) {
				set(file, 'limitError', true);
				isValid = false;
			}
			else if (!this.isValidAttachmentExtFn(file)) {
				setProperties(file, {
					validExtention: false,
					limitError: true
				 })
				isValid = false;
			}
			else {
				this._totalFileSize += size;
				set(file, 'limitError', false);
				isValid = true;
			}
		}
		if (index === this.allFiles.length - 1) {
			this._totalFileSize = 0;
		}
		return isValid;
	}),

	hideDropZone: computed('allFiles', 'overDropZone', function () {
		const notInDragZone = !this.overDropZone;
		const hasFiles = isPresent(this.allFiles);
		return notInDragZone && hasFiles;
	}),

	showDragAndDropErrorModal: computed('hasUnsupportedFiles', 'hasFolder', function () {
		return this.hasFolder || this.hasUnsupportedFiles;
	}),


	clientId: reads('currentAccount.installedApps.google_drive.client_id'),
	apiKey: reads('currentAccount.installedApps.google_drive.api_key'),
	oneDriveClientId: reads('currentAccount.installedApps.one_drive.client_id'),

	authOptions: computed('clientId', function () {
		return { 'client_id': get(this, 'clientId'), 'scope': [GOOGLE_DRIVE_AUTH_URL] };
	}),

	pickerOptions: computed('accessToken', 'apiKey', function () {
		return { 'accessToken': get(this, 'accessToken'), 'apiKey': get(this, 'apiKey') };
	}),

	willDestroyElement() {
		this._super(...arguments);
		get(this, 'boxSelect') && get(this, 'boxSelect')._destroy();
	},

	cloudApps: computed(function () {
		let installedApps = Object.keys(get(this, 'currentAccount.installedApps'));
		installedApps = installedApps.filter(app => ALLOWED_APPS.includes(app));

		return installedApps.map(app => {
			if (app in CLOUD_STORAGE_INTEGRATIONS) {
				return CLOUD_STORAGE_INTEGRATIONS[app];
			}
		});
	}),

	init() {
		this._super(...arguments);
		this.updateExistingAttachments();
		this.initializeCloudApps();
		this.initializeData();
	},

	didInsertElement() {
		this._super(...arguments);
		const containerId = this.allowDragAndDrop ? `#attachment-list-container-with-drop-area-${this.dragDropId}` : '.attachment-list-container';
		set(this, 'attachmentListContainer', this.element.querySelector(containerId));
	},

	updateExistingAttachments() {
		const existingAttachments = get(this, 'allFilesWithoutSort');
		existingAttachments.forEach(file => file.attachedOn = Date.now());
		set(this, '_existingAttachments', existingAttachments);
	},

	initializeData() {
		set(this, 'selectedAttachId', this.selectedAttachmentId || '');
	},

	didUpdateAttrs() {
		const existingAttachments = get(this, '_existingAttachments') || [];
		const updatedAttachments = get(this, 'allFilesWithoutSort');
		const difference = existingAttachments
			.filter(file => !updatedAttachments.includes(file))
			.concat(updatedAttachments.filter(file => !existingAttachments.includes(file)));

		difference.forEach(file => {
			if (existingAttachments.includes(file)) {
				// delete case, in case of canned response attachments we wont delete the actual attachment we just remove the link in the model. so if same canned response is added again attachedOn property will exist if we dont delete the property
				delete file.attachedOn;
			} else {
				// add case
				file.attachedOn = Date.now();
			}
		});
		setProperties(this, {
			_existingAttachments: updatedAttachments,
			selectedAttachId: this.selectedAttachmentId || ''
		});
	},

	googleInit() {
		if (!gapi) {
			return;
		}
		const hasDriveInstalled = A(get(this, 'cloudApps')).findBy('provider', 'google_drive')
			if(hasDriveInstalled) {
				injectScripts(GOOGLE_AUTH).then().then(() => {
					gapi.load('picker');
				})
				.catch(() => {
					get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
				});
			}

	},

	launchOneDrivePicker() {
		const oneDriveQueryParams = "select=id,name,webUrl";
		const odOptions = {
			clientId: this.oneDriveClientId,
			action: "query",
			multiSelect: true,
			advanced: {
				//window object is used for cname account ie: parent account will have parent domain, cname account will have cname domain.
				redirectUri: this.intl.formatMessage(ONEDRIVE_REDIRECT_URI, { host: window.location.origin }),
				queryParameters: oneDriveQueryParams
			},
			success: (files) => {
				this.attachCloudFiles('one_drive', files.value);
			},
			error: () => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		};
		window.OneDrive.open(odOptions);
	},

	createGooglePicker(options, callback) {
		let picker = new google.picker.PickerBuilder()
			.setOAuthToken(options.accessToken)
			.setDeveloperKey(options.apiKey)
			.addView(new google.picker.DocsView()
				.setIncludeFolders(true)
				.setSelectFolderEnabled(true)
			)
			.addView(new google.picker.View(google.picker.ViewId.RECENTLY_PICKED))
			.addView(new google.picker.DocsUploadView())
			.enableFeature(google.picker.Feature.MULTISELECT_ENABLED)
			.setTitle(get(this, 'intl').t('fs.form.attachfile.google_drive_title'))
			.setCallback(callback)
			.build();

		picker.setVisible(true);

	},
	handleAuthResult(result){
		if (result && result.access_token) {

			set(this, 'accessToken', result.access_token);
			this.send('loadPicker', 'google_drive');

		} else if (result.error !== 'popup_closed_by_user') {

			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));

		}
	  else if (result && !result.access_token && result.error){
			get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
		}
	},

	pickerCallback(data) {
		if (data.action == google.picker.Action.PICKED) {
			this.attachCloudFiles('google_drive', data.docs);
		}
	},

	initializeCloudApps() {
		get(this, 'cloudApps').forEach(app => {

			if (app.provider === 'dropbox') {
				set(app, 'data-app-key', get(this, 'currentAccount.installedApps.dropbox'));
			}

			injectScripts(app).then(() => {

				if (!get(this, 'isDestroyed') && !get(this, 'isDestroying')) {

					// render box
					if (app.provider === "box" && !get(this, 'boxSelect')) {
						set(this, 'boxSelect', new BoxSelect());
						get(this, 'boxSelect').success(get(this, 'attachCloudFiles').bind(this, 'box'));
					}

					if (app.provider === 'google_drive') {
						this.googleInit();
					}
				}
			});
		});
	},

	canUploadFile(file) {
		// 1. check if total limit has been crossed
		// 2. even if some of the files has execeeded the limits, but few files can be uploaded within the size limit.
		//    In that case check if that file has limitError and perform operation accordingly.
		if(this.filesExceedingMaxSize.length !== 0 && file.limitError || file.limitError) return false;
		if((this.inValidExtAttachments.length !== 0 && !file.validExtention) || !file.validExtention) return false;

		return !file.limitError && !file.uploadOnProgress && !file.failed && !file.attachmentUrl && !file.provider && !file.applicationId;
	},

	cloudFileDownloadUrl(provider) {
		return CLOUD_FILE_DOWNLOAD_URL[provider];
	},

	isValidAttachmentExtFn(file) {

		if(file.isValid) {
			return true;
		}

		if(this.allowedAttachmentExts?.length > 0) {
			//Check for valid attachment extension and empty attachment
			let ext = getFileExtension(file.name);
			return (this.currentAccount.isEmptyAttachmentExtAllowed && ext === "") || this.allowedAttachmentExts.includes(ext);
		}
		return true;
	},

	prepareUpload() {
		// prepareUpload is called when an attachemnt is deleted and for the last attachemnt delete, the component is destroyed.
		if(this.isDestroyed) return;

		get(this, 'files').forEach((file) => {
			if (this.canUploadFile(file)) {
				this.isAttachmentUploaded && this.isAttachmentUploaded(false);
				set(file, 'uploadOnProgress', true);
				this.onFileUpdate && this.onFileUpdate(file);

				let reader = new FileReader();
				reader.onload = () => {
					let taskInstance = this.uploadFileService.perform(file, reader);
					set(file, 'taskInstance', taskInstance);
					this.onFileUpdate && this.onFileUpdate(file);
				};

				reader.readAsDataURL(file);
			}
		});
	},

	uploadFileService: task(function* (file, reader) {
		let data = null;
		let attachmentContent = Object.assign({}, {
			'content': reader.result
		}, file);

		delete attachmentContent.fileSize;

		let newFile;
		try {
			if (this.useItilAttachment) {
				newFile = get(this, 'store').createRecord('itilAttachment', attachmentContent);
			}
			else {
				newFile = get(this, 'store').createRecord('attachment', attachmentContent);
			}
			data = yield newFile.save();

			set(file, 'id', data.id);
			set(file, 'attachmentUrl', data.attachmentUrl);
			set(file, 'uploadOnProgress', false);
			set(file, 'canonicalPath', data.canonicalPath);
			set(file, 'isNewFile', true);

			this.processUpdate('create');

			// Using translateSafeArgs is a temp solution, the proper fix should be implemented in the pirate placeholder logic within the intl service.
			AllyUtils.announceInLiveRegion(
				`.live-region-for-${get(this, 'inputId')}`,
				translateSafeArgs(this.intl, 'fs.form.attachfile.added_attachment', { attachment: htmlEscape(file.name) })
			);
		} finally {
			if (data == null) {
				set(file, 'uploadOnProgress', false);
				set(file, 'failed', true);
				set(file, 'isNewFile', true);

				this.onFileUpdate && this.onFileUpdate(file);
			}
		}
	}).enqueue(),

	// Fetch uploaded File's ID and calls onUpdate() - External Function
	processUpdate(type) {
		const fileId = get(this, 'files').filter(item => item.attachmentUrl !== undefined && !item.applicationId).map(attachment => attachment.id);
		if (this.onUpdate) {
			this.onUpdate(fileId, type, this.files.length);
		}
	},

	attachCloudFiles(provider, selectedfilesFromCloud) {
		selectedfilesFromCloud.map(async (cloudFile) => {
			const attachmentUrlKey = this.cloudFileDownloadUrl(provider);
			const attachmentUrl = attachmentUrlKey ? cloudFile[attachmentUrlKey] : (cloudFile.link || cloudFile.url);
			let newCloudfile = await get(this, 'store').createRecord('cloudFile', {
				attachmentUrl: attachmentUrl,
				name: cloudFile.name,
				provider: provider
			});
			if (this.onCloudFileSelected) {
				this.onCloudFileSelected(newCloudfile)
			}

		});
	},

	toggleDropZone(isVisible, event) {
		if (event) {
			event.preventDefault();
			event.stopPropagation();
		}
		const callback = () => {
			set(this, 'overDropZone', isVisible);
		};
		debounce(this, callback, DRAG_DROP_EVENTS_DELAY);
	},

	getExtension(name) {
		if (name) {
			const regexForType = /\.[0-9a-z]+$/i;
			const matches = name.match(regexForType);
			return matches?.[0];
		}
	},

	isFileTypeSupported(file) {
		if (!this.enableFileTypeCheck) return this.isFolder(file) ? false : true;
		//if acceptType is not set, then return true — consider it as default or as the “All file types” option selected, meaning all file types are supported.
		if (!this.acceptType) return true;
		const supportedTypes = this.acceptType?.split(',');
		// we cannot depend on file.type as it returns mime type instead of file extension, also for some type of files like .dmg file.type will be empty
		const extension = this.getExtension(file.name);
		return supportedTypes?.includes(extension);
	},

	isFolder(file) {
		return !file.type && !this.getExtension(file.name);
	},

	isSupportedFileTypeForCarousel(file) {
		const isSupportedType = (type) => ATTACHMENT_CAROUSEL_SUPPORTED_TYPES.includes(type)
		let isSupported = isSupportedType(file?.contentType) || isSupportedType(file?.contentContentType);

		if (!isSupported) {
			const extension = this.getExtension(file.name);
			const type = extension ? extension.split('.')?.[1] : '';
			isSupported = type ? isSupportedType(`image/${type}`) : false;
		}
		return isSupported;
	},

	toggleModal(files) {
		for (let i = 0; i < files.length; i++) {
			if (this.hasFolder && this.hasUnsupportedFiles) {
				// no need to iterate further as there is both unsupported files and folder
				break;
			}
			if (this.isFolder(files[i])) {
				set(this, 'hasFolder', true);
			} else if (!this.isFileTypeSupported(files[i])) {
				set(this, 'hasUnsupportedFiles', true);
			}
		}
		if (this.hasFolder && this.hasUnsupportedFiles) {
			const warningMsg = this.intl.t(UNSUPPORTED_DATA_WARNINGS.filesAndFolder, {
				'attrs': 'target="_blank" rel="noopener noreferrer" href=' + this.learnMoreUrl,
				'open_icon': svgJar.compute(['open-new-tab'], { 'class': 'mb-1 mr2 ml2 ember-svg size-12' })
			});
			set(this, 'dropUnsupportedContentWarning', warningMsg);
		} else if (this.hasFolder) {
			set(this, 'dropUnsupportedContentWarning', get(this, 'intl').t(UNSUPPORTED_DATA_WARNINGS.folders));
		} else if (this.hasUnsupportedFiles) {
		const warningMsg = this.intl.t(UNSUPPORTED_DATA_WARNINGS.files);
			set(this, 'dropUnsupportedContentWarning', warningMsg);
		} else {
			set(this, 'dropUnsupportedContentWarning', '');
		}
	},
	initGoogleAuthToken(authOptions){
		let scope = authOptions.scope.join(' ')
		let client =  window.google.accounts.oauth2.initTokenClient({
			client_id: authOptions.client_id,
			scope: scope,
			callback: this.initGoogleAuthTokenSuccess.bind(this)
		})
		client.requestAccessToken();
	},
	initGoogleAuthTokenSuccess(response){
    this.handleAuthResult(response).bind(this);
		return;
	},
	actions: {
		onDragEnter(context, event) {
			context.toggleDropZone(true, event);
		},
		onDragOver(context, event) {
			context.toggleDropZone(true, event);
		},
		onDragLeave(context, event) {
			context.toggleDropZone(false, event);
		},
		onDrop(context, event) {
			// if field is disabled prevent dropping of files
			if(event.target.closest('.attach-files').hasAttribute('aria-disabled') === true) return false;

			context.toggleDropZone(false, event);
			let files = Array.from(event.dataTransfer.files);

			// If the multiple is set as false and more than one file is being dragged and dropped
			if (!context.multiple) {
				if (context.allFiles?.length > 0 || files.length > 1) {
					let multipleUploadErrorMsg = context.intl.t('fs.form.attachfile.drop_multiple_file_warning');
					context.flashMessages.danger(multipleUploadErrorMsg);
					return false;
				}
			}
			context.toggleModal(files);
			files = files.filter(file => context.isFileTypeSupported(file));
			if (files.length === 0) return;
			context.actions.onFileSelect.call(context, files);
		},
		clearModalError(context, isCloseAction) {
			setProperties(context, { hasFolder: false, hasUnsupportedFiles: false });
			if (isCloseAction && context.onDragAndDropErrorModalClose) {
				context.onDragAndDropErrorModalClose();
			}
		},

		loadPicker(app, dropdown) {
			if (app === 'google_drive') {

				if (get(this, 'accessToken')) {
					this.createGooglePicker(get(this, 'pickerOptions'), this.pickerCallback.bind(this));
				} else {
					this.initGoogleAuthToken(get(this, 'authOptions'));
				}

			} else if (app === 'one_drive') {
				this.launchOneDrivePicker();
			} else if (app === 'box' && get(this, 'boxSelect')) {

				get(this, 'boxSelect').launchPopup();

			} else if (app === 'dropbox') {

				Dropbox.choose({
					success: this.attachCloudFiles.bind(this, 'dropbox')
				});

			}

			dropdown && dropdown.actions.close();
		},

		onFileSelect(selectedFiles) {

			this.filesToUpload.clear();
			//Check if file selected action is passed-then call it

			Array.from(selectedFiles).forEach((currentFile) => {
				let fileLastModifiedAt = getLastFileModifiedTime(currentFile.lastModified);
				// Validation & Setting API / Model properties
				currentFile.limitError = (currentFile.size >= get(this, 'sizeLimit'));
				currentFile.contentUpdatedAt = fileLastModifiedAt;
				currentFile.contentFileName = currentFile.name;
				currentFile.contentFileSize = currentFile.size;
				currentFile.contentContentType = currentFile.type;
				currentFile.fileSize = currentFile.size;
				//Check for valid extension/attachment type
				currentFile.validExtention = this.isValidAttachmentExtFn(currentFile);
				get(this, 'filesToUpload').pushObject(currentFile);
			});
			if (this.onFileSelected) {
				this.onFileSelected(this.filesToUpload)
			}
			event.target.value = '';
			this.prepareUpload();
		},

		deleteFile(targetFile) {
			if (this.localAttachments.includes(targetFile)) {
				if (targetFile.id && !(this.skipAttachmentDeletionFromDB && this.skipAttachmentDeletionFromDB(targetFile.id))) {
					let modelType = 'attachment';
					if (this.useItilAttachment) {
						modelType = 'itilAttachment'
					}
					get(this, 'store').findRecord(modelType, targetFile.id, {
						backgroundReload: false
					}).then(uploadedFile => {
						//  For saved shared attachments, instead deletion, unlinking from parent entity should be performed
						// sharedAttachableId -> parent entity from which attachment is copied id
						let canUnlink = this.sharedAttachableId && (targetFile.attachableType === "Account" || (targetFile.attachableType !== "Account" && targetFile.parentId != this.sharedAttachableId))
						const isCloudAttachment = targetFile.provider;
						if ( canUnlink ) {
							get(this, 'fetch').request(`attachments/${targetFile.id}`, {
								method: 'PUT',
								body: {shared_attachable_id: this.sharedAttachableId}
							})
							.catch(() => {
								get(this, 'flashMessages').danger(get(this, 'intl').t('fs.errors.something_went_wrong'));
							});
						}
						else {
							uploadedFile.destroyRecord().then(() => {
								get(this, 'flashMessages').success(get(this, 'intl').t('fs.form.attachfile.delete_success_message'));
								// once a file is deleted, we can check if any valid files are present
								// and upload them sequentially.
								this.prepareUpload();
								if(!isCloudAttachment && this.afterAttachmentDeleted) {
									this.afterAttachmentDeleted();
								}
							});
						}
					});
				}
				if (this.deleteAttachment) {
					this.deleteAttachment(targetFile);
				}
			} else if (this.sharedFilesList.includes(targetFile)) {
				// we should not delete actual attachment from db in case of shared attachments
				if (this.deleteSharedAttachment) {
					this.deleteSharedAttachment(targetFile);
					get(this, 'flashMessages').success(get(this, 'intl').t('fs.form.attachfile.delete_success_message'));
				}
			}
		},

		deleteCloudFile(targetFile) {
			if (targetFile.id && !(this.skipCloudFileDeletionFromDB && this.skipCloudFileDeletionFromDB(targetFile.id)))  {
				get(this, 'fetch').request(`cloud_files/${targetFile.id}`, { method: 'DELETE' });
			}

			if (this.deleteCloudFile) {
				get(this, 'flashMessages').success(get(this, 'intl').t('fs.form.attachfile.delete_success_message'));
				this.deleteCloudFile(targetFile);
			}
		},

		retry(targetFile) {
			get(this, 'files').map((file) => {
				if (file === targetFile)
					set(file, 'failed', false);
			});
			this.prepareUpload();
		},

		cancelUpload(targetFile) {
			let uploadTask = get(targetFile, 'taskInstance');
			uploadTask.cancel();

			if (this.deleteAttachment) {
				this.deleteAttachment(targetFile);
			}

			let totalUploadedFileIds = get(this, 'files').filter(item => item.attachmentUrl !== undefined && !item.applicationId).length;
			let totalFiles =  this.files.length;
			if (totalUploadedFileIds === totalFiles) {
				this.isAttachmentUploaded && this.isAttachmentUploaded(true);
			}

		},

		triggerAttachment(inputId, dropdown) {
			document.getElementById(inputId).click();
			dropdown.actions.close();
		},
		attachmentClicked(file, ev) {
			// inside card, exluding clickable elem, to avoid click conflict.
			const excludeElems = 'button, a[download], a.attachment-download-link';
			const shouldShowInCarouselView = this.isSupportedFileTypeForCarousel(file);
			const isUploadedFromCloud = file.provider ? true : false; //exclude dropbox/box/drive cloud files in Carousel view
			const isAttachmentFromAttachmentPreview = ev.target.closest('.attachment-preview-modal');
			// Show preview only for image and PDF files.
			const isSupportedFileType = SUPPORTED_FILE_TYPES.includes(getFileType(file));
			const canShowAttachmentPreview = isAttachmentFromAttachmentPreview || isSupportedFileType;

			if (this.onClickAttachment && canShowAttachmentPreview && !isUploadedFromCloud && !ev.target.closest(excludeElems)) {
				if (file.attachableType !== 'Account') { // show preview for all except canned response
					ev.preventDefault();
					this.onClickAttachment(file);
				}
			} else if (this.showAttachmentViewer && shouldShowInCarouselView && !isUploadedFromCloud && !ev.target.closest(excludeElems)) {
				ev.preventDefault();
				const attachmentIndex = this.validImageFilesList.findIndex(attachment => attachment.id === file.id);
				set(this, 'selectedAttachmentIndex', attachmentIndex);
				set(this, 'selectedAttachment', file.id);
				set(this, 'attachmentCarouselVisible', true);
			}
		},
		closeAttachmentCarousel() {
			const returnFocusToId = `#attachment-${get(this, 'selectedAttachment')}`
			document.querySelector(returnFocusToId)?.focus();
			set(this, 'attachmentCarouselVisible', false);
		}
	},
	// External Function Call
	onUpdate() { }
});
