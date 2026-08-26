(function ($) {
    $.fn.attachmentUpload = function (options) {
        var settings = $.extend({
            fieldName: '',
            maxFiles: 10,
            maxFileSize: MAX_ATTACHMENT_LIMIT * 1024 * 1024, // MB
            uploadEndpoint: 'your-upload-endpoint',
            acceptedFormats: ['pdf', 'png']
        }, options);

        return this.each(function () {
            var $attachmentInput = $(this);
            var $attachmentList = $attachmentInput.find('.attachment-list');
            var $attachmentCount = $attachmentInput.find('.attachment-count');
            var $removeAllButton = $attachmentInput.find('.remove-all');
            var $submitBtn = $('[type="submit"]');
            var $attachmentFileInput = $attachmentInput.find('.attachment-input');
            var $attachmentHintText = $attachmentInput.parent('.attachment').children('.attachment-hint-text');

            var uploadedFilesCount = 0;
            var uploadInProgress = false;
            var retryFileMap = {};
            var fileSizeMap = {};
            var filesSize = 0;
            var validationErrors = {
                format: false,
                count: false,
                size: false,
                totalSize: false
            };

            $removeAllButton.on('click', function () {
                setInputEditableState('disable');
                $.when.apply($, deleteAllFiles())
                    .then(function () {
                        $attachmentList.empty();
                        uploadedFilesCount = 0;
                        updateFileCount();
                        $attachmentInput.removeClass('has-error unsupported-format exceeded-count exceeded-size exceeded-total-size has-required-error');
                        setInputEditableState('enable');
                        $attachmentCount.closest('.attachment-info').addClass('hide');

                        retryFileMap = {};
                        filesSize = 0;
                        validationErrors = {
                            format: false,
                            count: false,
                            size: false,
                            totalSize: false
                        };
                        $attachmentInput.closest('.attachment').children('.error-container').remove();
                        $attachmentHintText.removeClass('hide');
                    })
                    .fail(function (err) {
                        console.warn('Error removing all files:', err);
                    })
                    .always(function () {
                        setInputEditableState('enable');
                    });
            });

            $attachmentInput.on('click', '.attachment-remove-btn', function () {
                var attachmentItem = $(this).closest('.attachment-item');
                var fileId = attachmentItem.data('file-id');
                var classList = attachmentItem.attr("class");

                if (!fileId) {
                    var retryId = attachmentItem.data('retry-id');
                    attachmentItem.remove();
                    resetValidationAndState(retryId, classList);
                    setInputEditableState('enable');
                    if (!$attachmentList.find('.attachment-item').length) {
                        $attachmentCount.closest('.attachment-info').addClass('hide');
                    }
                    return;
                }

                setInputEditableState('disable');
                handleFileRemoval(attachmentItem, fileId, classList);
            });

            $attachmentInput.on('click', '.retry', function () {
                var attachmentItem = $(this).closest('.attachment-item');
                if (validationErrors.count) { 
                    return;
                }
                var file = retryFileMap[attachmentItem.data('retry-id')];
                if (file) {
                    handleRetry(attachmentItem, file);
                }
            });

            function handleFileRemoval(attachmentItem, fileId, classList) {
                attachmentItem.find('.attachment-remove-btn').addClass('hide');
                attachmentItem.find('.attachment-loading').removeClass('hide');
                privateApiAjax({
                    type: 'DELETE',
                    url: `${settings.uploadEndpoint}/${fileId}`,
                    contentType: 'application/json',
                    success: function () {
                        attachmentItem.remove();
                        uploadedFilesCount-= 1;
                        updateFileCount();
                        resetValidationAndState(fileId, classList);
                        // Remove the 'remove all banner' if there are no more attachments
                        if (!$attachmentList.find('.attachment-item').length) {
                            $attachmentCount.closest('.attachment-info').addClass('hide');
                        }
                    },
                    error: function (err) {
                        console.warn('Error removing file:', err);
                    },
                    complete: function () {
                        setInputEditableState('enable');
                    }
                });
            }

            function handleRetry(attachmentItem, file) {
                attachmentItem.find('.retry').addClass('hide');
                attachmentItem.find('.attachment-loading').removeClass('hide');
                setInputEditableState('disable');
                uploadFile(file, attachmentItem)
                    .then(function () {
                        uploadedFilesCount++;
                        updateFileCount();
                        attachmentItem.removeClass('has-error');
                    })
                    .catch(function () {
                        attachmentItem.find('.retry').removeClass('hide');
                    })
                    .finally(function () {
                        setInputEditableState('enable');
                    });
            }

            function resetValidationAndState(fileId, classList) {
                filesSize = filesSize - (fileSizeMap[fileId] || 0);

                if (validationErrors.format && classList.includes('unsupported-format')) {
                    if (!$attachmentList.find('.unsupported-format').length) {
                        $attachmentInput.removeClass('unsupported-format');
                        validationErrors.format = false;
                    }
                }
                if (validationErrors.size && classList.includes('exceeded-size')) {
                    if (!$attachmentList.find('.exceeded-size').length) {
                        $attachmentInput.removeClass('exceeded-size');
                        validationErrors.size = false;
                    }
                }
                if (validationErrors.count && $attachmentList.children().length <= settings.maxFiles) {
                    validationErrors.count = false;
                    $attachmentList.children().removeClass('exceeded-count');
                    $attachmentInput.removeClass('exceeded-count');
                }
                if (validationErrors.totalSize && (filesSize <= settings.maxFileSize)) {
                    validationErrors.totalSize = false;
                    $attachmentList.children().removeClass('exceeded-total-size');
                    $attachmentInput.removeClass('exceeded-total-size');
                }

                applyValidationStates();
            }

            function applyValidationStates(iterationUpload) {
                if (iterationUpload && $attachmentInput.is('.unsupported-format, .exceeded-count, .exceeded-size, .exceeded-total-size')) return;
                
                var uploadHasErrors = Object.values(validationErrors || {}).includes(true);
                var $errorContainer = '';
                // Clear the errors before re-evaluating
                $attachmentInput.closest('.attachment').children('.error-container').remove();
                $attachmentHintText.removeClass('hide');
                
                // Remove required error
                $attachmentInput.removeClass('has-required-error');
                $attachmentInput.find('.attachment-required-error').remove();
                
                // Hide the hint text when there are errors and create the error container
                if (uploadHasErrors) {
                    $attachmentHintText.addClass('hide');
                    $errorContainer = jQuery('<div class="error-container"></div>');
                }

                if (validationErrors.format) {
                    $attachmentInput.addClass('has-error unsupported-format');
                    $errorContainer.append('<div class="validation-text unsupported-format-text">' + I18n.translate('js_translations.multifile_attachments.validation.format', { format: settings.acceptedFormats.join(', ').toUpperCase() }) + '</div>');
                } 
                if (validationErrors.count) {
                    $attachmentInput.addClass('has-error exceeded-count');
                    $errorContainer.append('<div class="validation-text exceeded-count-text">' + I18n.translate('js_translations.multifile_attachments.validation.count', { count: settings.maxFiles }) + '</div>');
                }
                if (validationErrors.size) {
                    $attachmentInput.addClass('has-error exceeded-size');
                    $errorContainer.append('<div class="validation-text exceeded-size-text">' + I18n.translate('js_translations.multifile_attachments.validation.size', { size: MAX_ATTACHMENT_LIMIT }) + '</div>');
                } 
                if (validationErrors.totalSize) {
                    $attachmentInput.addClass('has-error exceeded-total-size');
                    $errorContainer.append('<div class="validation-text exceeded-total-size-text">' + I18n.translate('js_translations.multifile_attachments.validation.total_size', { size: MAX_ATTACHMENT_LIMIT }) + '</div>');
                }
                
                if (uploadHasErrors) {
                    $attachmentInput.after($errorContainer);
                }
            }

            function deleteAllFiles() {
                var deletePromises = [];
                $attachmentList.find('.attachment-item').each(function () {
                    var fileId = $(this).data('file-id');
                    if (fileId) {
                        deletePromises.push(deleteFile(fileId));
                    }
                });
                return deletePromises;
            }

            function deleteFile(fileId) {
                return privateApiAjax({
                    type: 'DELETE',
                    url: `${settings.uploadEndpoint}/${fileId}`,
                    contentType: 'application/json'
                });
            }

            function privateApiAjax(payload) {
                var defaults = {
                    contentType: 'application/json',
                    beforeSend: function (jqXHR, settings) {
                        if (window.APP_ENV === 'development') {
                            settings.crossDomain = true;
                            settings.xhrFields = { withCredentials: true };
                        }
                    },
                    error: function (jqXHR, textStatus, errorThrown) {
                        console.error(jqXHR, textStatus, errorThrown);
                    }
                };

                return $.ajax($.extend(defaults, payload));
            }

            function getLastFileModifiedTime(lastModified) {
                if (lastModified > 0) {
                    return parseInt(lastModified, 10) / 1000;
                }
                return moment.utc().unix() + moment.utc().milliseconds() / 1000;
            }

            function uploadFile(file, $attachmentItem) {
                return new Promise(function (resolve, reject) {
                    var reader = new FileReader();
                    let fileLastModifiedAt = getLastFileModifiedTime(file.lastModified);
                    reader.onload = function () {
                        var fileContent = {
                            'content': reader.result,
                            'content_updated_at': fileLastModifiedAt,
                            'content_file_name': file.name,
                            'content_file_size': file.size,
                            'content_content_type': file.type
                        };

                        privateApiAjax({
                            type: 'POST',
                            url: settings.uploadEndpoint,
                            contentType: 'application/json',
                            data: (typeof ItilUtil !== 'undefined') ? ItilUtil.protoJSONStringify(fileContent) : JSON.stringify(fileContent),
                            success: function (savedFile) {
                                $attachmentItem.attr('data-file-id', savedFile.id);
                                $attachmentItem.append('<input type="hidden" class="uploaded-attachment" name="' + settings.fieldName + '" value="' + savedFile.id + '">');
                                $attachmentItem.find('.attachment-loading').addClass('hide');
                                if (typeof attachmentsMeta !== 'undefined') {
                                    attachmentsMeta[savedFile.id] = {
                                        name: savedFile.name,
                                        attachment_url: savedFile.attachment_url
                                    };
                                }
                                fileSizeMap[savedFile.id] = file.size;
                                resolve();
                            },
                            error: function () {
                                $attachmentItem.find('.attachment-loading').addClass('hide');
                                $attachmentItem.find('.retry').removeClass('hide');
                                var retryId = new Date().getTime();
                                $attachmentItem.attr('data-retry-id', retryId);
                                retryFileMap[retryId] = file;
                                fileSizeMap[retryId] = file.size;
                                $attachmentItem.addClass('has-error');
                                reject();
                            }
                        });
                    };
                    reader.onerror = function () {
                        reject(reader.error);
                    };
                    reader.readAsDataURL(file);
                });
            }

            function getFileSize(bytes) {
                const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB'];
                if (bytes === 0) return '0 Byte';
                const i = parseInt(Math.floor(Math.log(bytes) / Math.log(1024)));
                return Math.round(bytes / Math.pow(1024, i), 2) + ' ' + sizes[i];
            }

            function updateFileCount() {
                $attachmentCount.text(uploadedFilesCount);
            }

            function setInputEditableState(state) {
                if (state === 'disable') {
                    $submitBtn.attr('disabled', true);
                    $attachmentFileInput.attr('disabled', true);
                } else {
                    if (!$('.attachment-input .attachment-loading:not(.hide)').length) {
                        $submitBtn.attr('disabled', false);
                        $attachmentFileInput.attr('disabled', false);
                    }
                }
            }

            function addFile(file) {
                $attachmentCount.closest('.attachment-info').removeClass('hide');

                var isValidFile = true;
                var fileClass = '';
                var loaderClass = '';

                var lastDotIndex = file.name.lastIndexOf('.');
                var name = file.name.slice(0, lastDotIndex);
                var extension = file.name.slice(lastDotIndex + 1);
                if (settings.acceptedFormats.indexOf(extension.toLowerCase()) === -1) {
                    validationErrors.format = true;
                    isValidFile = false;
                    loaderClass = 'hide';
                    fileClass += ' has-error unsupported-format';
                }

                if ($attachmentList.children().length >= settings.maxFiles) {
                    validationErrors.count = true;
                    fileClass += ' has-error exceeded-count';
                }

                var retryId = new Date().getTime();
                fileSizeMap[retryId] = file.size;
                filesSize += file.size;
                if (file.size > settings.maxFileSize) {
                    validationErrors.size = true;
                    isValidFile = false;
                    loaderClass = 'hide';
                    fileClass += ' has-error exceeded-size';
                } else if (filesSize > settings.maxFileSize) {
                    validationErrors.totalSize = true;
                    fileClass += ' has-error exceeded-total-size';
                }

                var $attachmentItem = $('<div class="attachment-item ' + fileClass + '" data-retry-id="' + retryId + '">' +
                    '<img src="/images/itil/eob/file-gray.svg" class="attachment-icon" aria-hidden="true">' +
                    '<div class="attachment-name ellipsis" aria-hidden="true" title="' + file.name + '">' + file.name + '</div>' +
                    '<div class="attachment-size">(' + getFileSize(file.size) + ')</div>' +
                    '<button type="button" class="retry hide">' + I18n.translate('js_translations.multifile_attachments.retry') + '</button>' +
                    '<button type="button" class="attachment-remove-btn">' +
                    '<img class="attachment-close-icon" alt="' + I18n.translate('js_translations.multifile_attachments.remove', { name: file.name }) + '" src="/images/portal_v2/close.svg">' +
                    '</button>' +
                    '<img class="attachment-loading ' + loaderClass + '" alt="' + I18n.translate('js_translations.multifile_attachments.loading', { name: file.name }) + '" src="/images/portal_v2/loading-black.svg">' +
                    '</div>');
                $attachmentList.append($attachmentItem);

                if (isValidFile) {
                    if (validationErrors.count || validationErrors.totalSize) {
                        $attachmentItem.find('.attachment-loading').addClass('hide');
                        $attachmentItem.find('.retry').removeClass('hide');
                        retryFileMap[retryId] = file;
                        isValidFile = false;
                    }
                } else {
                    $attachmentInput.addClass('has-error');
                }

                return {
                    valid: isValidFile,
                    attachmentItem: $attachmentItem
                };
            }


            function handleFiles(files) {
                setInputEditableState('disable');
                uploadInProgress = true;
                var chosenFiles = [];
                var iterationUpload = $attachmentList.children().length;

                for (var i = 0; i < files.length; i++) {
                    chosenFiles.push(addFile(files[i]));
                }

                applyValidationStates(iterationUpload);

                function uploadNextFile(index) {
                    if (index < chosenFiles.length) {
                        var attachedFile = chosenFiles[index];
                        if (attachedFile.valid && $attachmentList.find(attachedFile.attachmentItem).length) {
                            uploadFile(files[index], attachedFile.attachmentItem)
                                .then(function () {
                                    uploadedFilesCount++;
                                    updateFileCount();
                                    uploadNextFile(index + 1); // Proceed to the next file
                                })
                                .catch(function () {
                                    // Error uploading file, proceed to the next file
                                    uploadNextFile(index + 1);
                                });
                        } else {
                            // Invalid file, proceed to the next file
                            uploadNextFile(index + 1);
                        }
                    } else {
                        // All files have been processed
                        setInputEditableState('enable');
                        uploadInProgress = false;

                        if (!$attachmentList.find('.has-error').length) {
                            $attachmentInput.removeClass('has-error');
                            $attachmentInput.removeClass('unsupported-format');
                            $attachmentInput.removeClass('exceeded-count');
                            $attachmentInput.removeClass('exceeded-size');
                            $attachmentInput.removeClass('exceeded-total-size');
                        }
                        
                        //Set value empty after upload else the change event will not fire on reupload of same file
                        if ($attachmentFileInput && $attachmentFileInput.val) {
                            $attachmentFileInput.val('');
                        }
                    }
                }

                // Start uploading files sequentially
                uploadNextFile(0);
            }


            function handleDragOver(e) {
                e.preventDefault();
                $attachmentInput.addClass('highlight');
            }

            function handleDragLeave() {
                $attachmentInput.removeClass('highlight');
            }

            function handleDrop(e) {
                e.preventDefault();
                $attachmentInput.removeClass('highlight');
                if (!uploadInProgress) {
                    handleFiles(e.originalEvent.dataTransfer.files);
                }
            }

            function handleInputChange() {
                if (!uploadInProgress) {
                    handleFiles($attachmentInput.find('.attachment-input')[0].files);
                }
            }

            $attachmentInput.on('dragover', handleDragOver);
            $attachmentInput.on('dragleave', handleDragLeave);
            $attachmentInput.on('drop', handleDrop);
            $attachmentFileInput.on('change', handleInputChange);
            $attachmentInput.on('click', function(event) {
                if (event.srcElement && event.srcElement.tagName === 'DIV') {
                    $attachmentInput.find('input').trigger('click', function(e) {
                        e.stopPropagation();
                    });
                } 
            });
        });
    };
})(jQuery);

function areAttachmentFieldsValid(form, requiredErrorMsg) {
    var valid = true;
    var fields = form.find('.control-element.attachment-input');

    if (fields.length) {
        fields.each(function () {
            var inputEl = jQuery(this);
            var $attachmentHintText = inputEl.parent('.attachment').children('.attachment-hint-text');
            $attachmentHintText.removeClass('hide');
            
            if (inputEl.is('.unsupported-format, .exceeded-count, .exceeded-size, .exceeded-total-size')) {
                valid = false;
            } else if (inputEl.is('.required') && inputEl.is(':visible')) {
                if (inputEl.hasClass('has-required-error')) {
                    inputEl.find('.attachment-required-error').remove();
                }
                if (!inputEl.find('.uploaded-attachment').length) {
                    inputEl.addClass('has-required-error');
                    inputEl.append('<label class="attachment-required-error">' + requiredErrorMsg + '</label>');
                    valid = false;
                }
            }
            if (!valid) {
                $attachmentHintText.addClass('hide');
            }
        });
    }

    return valid;
}
