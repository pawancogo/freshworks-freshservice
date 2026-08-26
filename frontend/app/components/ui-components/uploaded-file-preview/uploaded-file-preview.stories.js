import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';

export default {
    component: 'UiComponentsUploadedFilePreview',
    parameters: {
        docs: {
            description: {
                component: "This component displays the preview of uploaded files in an attachment formserv field. It shows the total count of files successfully uploaded and a 'Remove all' button to delete all files."
            }
        }
    }
}

export const Default = {
    render: (
        { files, ...args },
        { globals: { loadTranslations } }
    ) => {
        return {
            template: hbs`
                <UiComponents::UploadedFilePreview 
                    @files={{this.files}} 
                    @options={{this.options}}
                />
            `,
            context: {
                ...args,
                files,
                options: {
                    onFileUpload: (selectedFiles) => {
                        selectedFiles.map((item) => {
                            files.pushObject(item);
                        });
                    },
                    onRemove(targetFile) {
                        files.removeObject(targetFile);
                    },
                },
                loadTranslations: loadTranslations(),
            },
        };
    },

    name: 'Default',

    argTypes: {
        files: {
            description: 'The list of attachments. Pass an Ember Array containing the attachments to be displayed. Each attachment should be an object with the desired properties, such as id, name, and url.',
            type: {
                name: 'array'
            }
        },
        options: {
            description: 'The formserv file-field fieldOptions object which contains callbacks like onFileUpload, onRemove and properties such as accept, loaderComponentPath etc.',
            type: {
                name: 'object'
            }
        }
    },

    args: {
        files: A([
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
            }
        ])
    }
};

