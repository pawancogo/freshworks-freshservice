import classic from 'ember-classic-decorator';
import BaseValidator from 'ember-cp-validations/validators/base';
import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { FILE_SIZE_40_MB_LIMIT } from 'freshservice/constants/attachments';
import { getFileExtension } from 'freshservice/utils/common';

/**
 * AttachmentFieldValidator - Validates the size of the attachments, attachment types and if any network error on upload
 * Usage example: 
 * logo: validator('attachment-field', {
    supportedTypes: '.jpg,.png,.pdf',
    maxFileCount: 3,
    messageKeys: {
      fileSizeLimitError: 'fs.validation.attachment_validation.file_size_limit',
      invalidTypeError: 'fs.validation.attachment_validation.invalid_format_error',
      maxFilesError: 'fs.validation.attachment_validation.count'
    }
  }),
 */
@classic
class AttachmentFieldValidator extends BaseValidator {
  @service intl;
  @service currentAccount;

  /**
   * @param value any
   * @param options Object
   * @returns {boolean|String}
   */
  validate(values, options/*, model, attribute */) {
    const attachments = values ? Array.from(values) : A([]);
    let error = '';

    const supportedAttachmentTypes = options?.supportedTypes;
    const maxFileCount = options?.maxFileCount;
    const invalidTypeError = options?.messageKeys?.invalidTypeError;
    const maxFilesError = options?.messageKeys?.maxFilesError;
    const fileSizeLimit = options?.fileSizeLimit || FILE_SIZE_40_MB_LIMIT;
    const fileSizeLimitError = options?.messageKeys?.fileSizeLimitError;
    const fieldSizeLimit = options?.fieldSizeLimit;
    const fieldSizeLimitError = options?.messageKeys?.fieldSizeLimitError;
    const fieldSize = attachments.reduce((total, attachment) => total + (attachment?.get('contentFileSize') || 0), 0);

    if (maxFileCount && attachments.length > maxFileCount) {
      const defaultMaxFileCountError = this.intl.t('fs.validation.attachment_validation.count', { max_file_count: maxFileCount });
      const maxFileCountError = maxFilesError ? this.intl.t(maxFilesError, { max_file_count: maxFileCount, un_uploaded_files_count: attachments.length - maxFileCount }) : defaultMaxFileCountError;
      error = maxFileCountError;
    } else {
      attachments.forEach(value => {
        const contentFileSize = value?.get('contentFileSize') || value?.get('size');
        const fileExtension = getFileExtension(value?.get('contentFileName') || value?.get('name'));
        const fileSizeLimitInMB = fileSizeLimit ? (fileSizeLimit / (1024*1024)) : null;
        const fieldSizeLimitInMB = fieldSizeLimit ? (fieldSizeLimit / (1024*1024)) : null;
        
        if (supportedAttachmentTypes && !supportedAttachmentTypes.includes(fileExtension)) {
          const supportedFormats = supportedAttachmentTypes
            .split(',')
            .map(type => type.replace('.', '').toUpperCase())
            .join(', ');
          const defaultFileFormatError = this.intl.t('fs.validation.attachment_validation.invalid_format_error', { supported_formats: supportedFormats });
          const fileFormatError = invalidTypeError ? this.intl.t(invalidTypeError) : defaultFileFormatError;
          error = fileFormatError;
        } else if (isPresent(fieldSizeLimit) && isPresent(fieldSize) && fieldSize > fieldSizeLimit) {
          const defaultFileSizeError = this.intl.t('fs.validation.attachment_validation.file_size_limit', { size_limit: fieldSizeLimitInMB });
          const fileSizeError = fieldSizeLimitError ? this.intl.t(fieldSizeLimitError, { size_limit: fieldSizeLimitInMB }) : defaultFileSizeError;
          error = fileSizeError;
        } else  if (isPresent(contentFileSize) && contentFileSize > fileSizeLimit) {
          const defaultFileSizeError = this.intl.t('fs.validation.attachment_validation.file_size_limit', { size_limit: fileSizeLimitInMB });
          const fileSizeError = fileSizeLimitError ? this.intl.t(fileSizeLimitError, { size_limit: fileSizeLimitInMB }) : defaultFileSizeError;
          error = fileSizeError;
        }

      });
    }


    return error ? error : true;
  }
}

export default AttachmentFieldValidator;