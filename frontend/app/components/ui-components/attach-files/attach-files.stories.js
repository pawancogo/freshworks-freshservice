import { hbs } from 'ember-cli-htmlbars';

import { A } from '@ember/array';

export default {
  title: 'ui-components/attach-files',
  component: 'UiComponentsAttachFiles',
};

export const Default = {
  render: (
    { attachments = A([]), ...args },
    { globals: { loadTranslations } },
  ) => {
    return {
      template: hbs`
          {{#if this.translationsLoaded}}
            <UiComponents::AttachFiles
              @cloudFiles          = {{this.cloudFiles}}
              @attachments         = {{this.attachments}}
              @onFileSelected      = {{this.onFileSelected}}
              @onCloudFileSelected = {{this.onCloudFileSelected}}
              @onUpdate            = {{this.updateAttachments}}
              @deleteCloudFile     = {{this.deleteCloudFile}}
              @deleteAttachment    = {{this.deleteAttachment}}
              @allowDragAndDrop    = {{this.allowDragAndDrop}}
              @allowUpload         = {{true}}
              @onFileUpdate        = {{this.onFileUpdate}}
              @fieldState          = {{this.fieldState}}
              aria-required        = {{if this.fieldState.required 'true'}}
              @fileItemClass       = 'attach-file-action-button' />
          {{/if}}
        `,

      context: {
        ...args,
        attachments: A(attachments),
        loadTranslations: loadTranslations(),

        onFileSelected: (selectedFiles) => {
          selectedFiles.map((item) => {
            attachments.pushObject({
              contentContentType: item.contentContentType,
              contentFileName: item.contentFileName,
              contentFileSize: item.contentFileSize,
              contentUpdatedAt: item.contentUpdatedAt,
              fileSize: item.fileSize,
              limitError: item.limitError,
              validExtention: item.validExtention,
              lastModified: item.lastModified,
              lastModifiedDate: item.lastModifiedDate,
              name: item.name,
              size: item.size,
              type: item.type,
              webkitRelativePath: item.webkitRelativePath,
              isNew: true,
            });
          });
        },

        deleteAttachment(targetFile) {
          attachments.removeObject(targetFile);
        },
      },
    };
  },

  name: 'Default',

  args: {
    allowDragAndDrop: true,

    fieldState: {
      required: true,
    },
  },
};

export const ListFiles = {
  render: ({ attachments, ...args }, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
          {{#if this.translationsLoaded}}
            <UiComponents::AttachFiles
              @cloudFiles           = {{this.cloudFiles}}
              @attachments          = {{this.attachments}}
              @onFileSelected       = {{this.onFileSelected}}
              @onCloudFileSelected  = {{this.onCloudFileSelected}}
              @onUpdate             = {{this.updateAttachments}}
              @deleteCloudFile      = {{this.deleteCloudFile}}
              @deleteAttachment     = {{this.deleteAttachment}}
              @allowDragAndDrop     = {{this.allowDragAndDrop}}
              @allowUpload          = {{this.allowUpload}}
              @showAttachmentViewer = {{this.showAttachmentViewer}}
              @onFileUpdate         = {{this.onFileUpdate}}
              @fieldState           = {{this.fieldState}}
              aria-required         = {{if this.fieldState.required 'true'}} />
          {{/if}}
          {{#if (and this.showAttachmentViewer this.allowUpload)}}
            <center style='color:#E86F25'>
              NOTE: Any new uploads will not work in attachment previewer as this storybook does not have option to upload the files yet
            </center>
          {{/if}}
        `,

      context: {
        ...args,
        attachments: A(attachments),
        loadTranslations: loadTranslations(),

        onFileSelected: (selectedFiles) => {
          selectedFiles.map((item) => {
            attachments.pushObject(item);
          });
        },

        deleteAttachment(targetFile) {
          attachments.removeObject(targetFile);
        },
      },
    };
  },

  name: 'List Files',

  args: {
    allowUpload: true,

    fieldState: {
      required: false,
    },

    showAttachmentViewer: true,

    attachments: A([
      {
        id: 12312312,
        contentFileName: '.jpg',
        contentFileSize: 132312,
        contentContentType: 'jpg',
        name: 'Green Banner.jpg',
        size: 132312,
        contentType: 'image/jpg',
        attachmentUrl:
          '/a/assets/images/portal-designer/portal-banners/leaf-green.png',
        createdAt: '2023-06-21T09:16:32.737Z',
        updatedAt: '2023-06-21T09:16:32.737Z',
        active: true,
      },
      {
        id: 12312313,
        contentFileName: '.png',
        contentFileSize: 132312,
        contentContentType: 'png',
        name: 'halloween.png',
        size: 132312,
        contentType: 'image/png',
        attachmentUrl:
          '/a/assets/images/portal-designer/portal-banners/halloween.png',
        createdAt: '2023-06-21T09:16:32.737Z',
        updatedAt: '2023-06-21T09:16:32.737Z',
        active: true,
      },
      {
        id: 12312314,
        contentFileName: 'Sample Document.pdf',
        contentFileSize: 12312,
        contentContentType: 'pdf',
        name: 'Sample Document.pdf',
        size: 12312,
        contentType: 'pdf',
        attachmentUrl: 'http://github.com',
        createdAt: '2023-06-21T09:16:32.737Z',
        updatedAt: '2023-06-21T09:16:32.737Z',
        active: true,
      },
    ]),
  },
};
