import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { DEFAULT_FILE_SIZE_LIMIT } from 'freshservice/constants/attachments';

/**
 * AttachmentValidator - Validates the size of the attachment, attachment types and if any network error on upload
 * Usage example: 
 * logo: validator('attachment', {
 *  size_limit: 25*1024*1024,
		supportedTypes: ['image/png'],
		messageKeys: {
			sizeLimitError: 'fs.validations.size_limit',
			invalidTypeError: 'fs.validations.invalid_image_format',
			networkError: 'fs.validations.network_error'
		}
	}),
 */
@classic
class AttachmentValidator extends BaseValidator {
  @service intl;

  /**
	 * @param value any
	 * @param options Object
	 * @returns {boolean|String}
	 */
	validate(value, options/*, model, attribute */) {

    const contentFileSize = value?.get('contentFileSize');
    const contentContentType = value?.get('contentContentType');
    const networkError = value?.get('networkError');

    const supportedAttachmentTypes = options?.supportedTypes || [];
    const sizeLimit = options?.sizeLimit || DEFAULT_FILE_SIZE_LIMIT;

    let errorKey;

    if(isPresent(contentFileSize) && contentFileSize > sizeLimit) {
      errorKey = options?.messageKeys?.sizeLimitError || 'fs.validation.attachment_validation.size_limit';
    } else if(isPresent(contentContentType) && !supportedAttachmentTypes.includes(contentContentType)) {
      errorKey = options?.messageKeys?.invalidTypeError || 'fs.validation.attachment_validation.invalid_format';
    } else if(networkError) {
      errorKey = options?.messageKeys?.networkError || 'fs.validation.upload_error';
    }

    return errorKey ? this.intl.t(errorKey) : true;
	}
}

AttachmentValidator.reopenClass({
  getDependentsFor(attribute/*, options */) {
    return [
      `model.${attribute}.contentFileSize`,
      `model.${attribute}.contentContentType`, 
      `model.${attribute}.networkError`,
    ];
  }
});

export default AttachmentValidator;