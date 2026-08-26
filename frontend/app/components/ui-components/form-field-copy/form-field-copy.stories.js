import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
	title: 'ui-components/form-field-copy',
	component: 'UiComponentsFormFieldCopy',
	parameters: {
		docs: {
			description: {
				component: 'Component that displays content with a copy button to copy the content to the clipboard.'
			}
		},
	}
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
                {{#if this.translationsLoaded}}
									<UiComponents::FormFieldCopy
											@contentHeading={{this.contentHeading}}
											@content={{this.content}}
											@showBtnText={{this.showBtnText}}
											@customContentClass={{this.customContentClass}}
											@textPath={{this.textPath}}
											@isMultiLine={{this.isMultiLine}}
											@toolTipPosition={{this.toolTipPosition}}
											@copyContent={{this.copyContent}}	/>
                {{/if}}
              `,

			context: {
				...args,
				loadTranslations: loadTranslations(),
			},
		};
	},

	name: 'Default',

	argTypes: {
		contentHeading: {
			description: 'Heading for the content section',
			type: { name: 'string', required: false },
		},

		content: {
			description: 'Content that needs to be displayed. This content will be copied to the clipboard unless `copyContent` is provided.',
			type: { name: 'string', required: true },
		},
		isMultiLine: {
			description: 'Flag to indicate if the content is multiline',
			type: 'boolean',
		},
		customContentClass: {
			description: 'Custom CSS class for the content',
			type: 'string',
		},
		showBtnText: {
			description: 'Flag to show text on the copy button',
			type: 'boolean',
		},
		textPath: {
			description: 'Hint translation text. Defaults to `fs.common.copy(Copy)`',
			type: 'string',
		},
		copyContent: {
      description: 'Content that will be copied to the clipboard. This should be provided only if the copy content should be different from the displayed content.',
      type: { name: 'string', required: false },
    },
		toolTipPosition: {
			description: 'Position of tooltip. Defaults to `top`',
			type: 'select',
			options: [
				'top',
				'right',
				'bottom',
				'left',
				'top-left',
				'top-right',
				'bottom-left',
				'bottom-right',
			],
		},
	},

	args: {
		contentHeading: 'Default Heading',
		content: 'This is the default content. It can be copied to the clipboard.',
		isMultiLine: false,
		showBtnText: true,
		customContentClass: '',
		textPath: 'fs.common.copy',
		toolTipPosition: 'top',
		onCopy: function () {
			action('Copy button was clicked')();
		},

		type: 'button',
	},
};

export const MultiLineContent = {
	args: {
		contentHeading: "Default Heading",
		content: "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Nam convallis nisl nunc, eu venenatis magna lacinia et. Integer elementum, ligula hendrerit fringilla posuere, lorem elit aliquet lectus, ut aliquet augue felis at nibh. In tellus justo, cursus ut felis tincidunt, facilisis tempus diam. In ullamcorper a leo nec tempus. Aenean sollicitudin malesuada finibus. Suspendisse et augue vel velit iaculis sagittis eget gravida nisi. Fusce augue purus, placerat vel auctor sit amet, egestas dapibus ipsum. Phasellus vel felis elit. Nunc et urna ex. Morbi et felis fringilla, sagittis eros mollis, dapibus ligula. Praesent porttitor sodales hendrerit. Donec consequat fringilla mollis. Vestibulum ante ipsum primis in faucibus orci luctus et ultrices posuere cubilia curae; Nulla facilisi. Sed augue dui, egestas non lacus non, tempus cursus erat. Maecenas vel orci sit amet nulla volutpat sollicitudin vel id nulla.",
		isMultiLine: true,
		showBtnText: true,
		customContentClass: "dc",
		textPath: "fs.common.copy",
		toolTipPosition: "top",
		type: "button"
	},
	render: (
		args,
		{
			globals: {
				loadTranslations
			}
		}
	) => {
		return {
			template: hbs`
                {{#if this.translationsLoaded}}
                                    <UiComponents::FormFieldCopy
                                            @contentHeading={{this.contentHeading}}
                                            @content={{this.content}}
                                            @showBtnText={{this.showBtnText}}
                                            @customContentClass={{this.customContentClass}}
                                            @textPath={{this.textPath}}
                                            @isMultiLine={{this.isMultiLine}}
                                            @toolTipPosition={{this.toolTipPosition}}	/>
                {{/if}}
              `,
			context: {
				...args,
				loadTranslations: loadTranslations()
			}
		};
	},
	name: "Multi Line Content",
	argTypes: {
		contentHeading: {
			description: "Heading for the content section",
			type: {
				name: "string",
				required: false
			}
		},
		content: {
			description: "Content that needs to be displayed. This content will be copied to the clipboard unless `copyContent` is provided.",
			type: {
				name: "string",
				required: true
			}
		},
		isMultiLine: {
			description: "Flag to indicate if the content is multiline",
			type: "boolean"
		},
		customContentClass: {
			description: "Custom CSS class for the content",
			type: "string"
		},
		showBtnText: {
			description: "Flag to show text on the copy button",
			type: "boolean"
		},
		textPath: {
			description: "Hint translation text. Defaults to `fs.common.copy(Copy)`",
			type: "string"
		},
		toolTipPosition: {
			description: "Position of tooltip. Defaults to `top`",
			type: "select",
			options: [
				"top",
				"right",
				"bottom",
				"left",
				"top-left",
				"top-right",
				"bottom-left",
				"bottom-right"
			]
		}
	}
};

export const CustomClassContent = {
	args: {
		contentHeading: "Custom Class Heading",
		content: "This is custom class content.",
		isMultiLine: false,
		showBtnText: true,
		customContentClass: "cursor-pointer default-box-shadow",
		textPath: "fs.common.copy",
		toolTipPosition: "top",
		type: "button"
	},
	render: (
		args,
		{
			globals: {
				loadTranslations
			}
		}
	) => {
		return {
			template: hbs`
                {{#if this.translationsLoaded}}
                                    <UiComponents::FormFieldCopy
                                            @contentHeading={{this.contentHeading}}
                                            @content={{this.content}}
                                            @showBtnText={{this.showBtnText}}
                                            @customContentClass={{this.customContentClass}}
                                            @textPath={{this.textPath}}
                                            @isMultiLine={{this.isMultiLine}}
                                            @toolTipPosition={{this.toolTipPosition}}	/>
                {{/if}}
              `,
			context: {
				...args,
				loadTranslations: loadTranslations()
			}
		};
	},
	name: "Custom Class Content",
	argTypes: {
		contentHeading: {
			description: "Heading for the content section",
			type: {
				name: "string",
				required: false
			}
		},
		content: {
			description: "Content that needs to be displayed. This content will be copied to the clipboard unless `copyContent` is provided.",
			type: {
				name: "string",
				required: true
			}
		},
		isMultiLine: {
			description: "Flag to indicate if the content is multiline",
			type: "boolean"
		},
		customContentClass: {
			description: "Custom CSS class for the content",
			type: "string"
		},
		showBtnText: {
			description: "Flag to show text on the copy button",
			type: "boolean"
		},
		textPath: {
			description: "Hint translation text. Defaults to `fs.common.copy(Copy)`",
			type: "string"
		},
		toolTipPosition: {
			description: "Position of tooltip. Defaults to `top`",
			type: "select",
			options: [
				"top",
				"right",
				"bottom",
				"left",
				"top-left",
				"top-right",
				"bottom-left",
				"bottom-right"
			]
		}
	}
};

export const CustomButtonText = {
	args: {
		contentHeading: "Custom Class Heading",
		content: "This is custom class content.",
		isMultiLine: false,
		showBtnText: true,
		customContentClass: "",
		textPath: "fs.common.copy_url",
		toolTipPosition: "top",
		type: "button"
	},
	render: (
		args,
		{
			globals: {
				loadTranslations
			}
		}
	) => {
		return {
			template: hbs`
                {{#if this.translationsLoaded}}
                                    <UiComponents::FormFieldCopy
                                            @contentHeading={{this.contentHeading}}
                                            @content={{this.content}}
                                            @showBtnText={{this.showBtnText}}
                                            @customContentClass={{this.customContentClass}}
                                            @textPath={{this.textPath}}
                                            @isMultiLine={{this.isMultiLine}}
                                            @toolTipPosition={{this.toolTipPosition}}	/>
                {{/if}}
              `,
			context: {
				...args,
				loadTranslations: loadTranslations()
			}
		};
	},
	name: "Custom Button Text",
	argTypes: {
		contentHeading: {
			description: "Heading for the content section",
			type: {
				name: "string",
				required: false
			}
		},
		content: {
			description: "Content that needs to be displayed. This content will be copied to the clipboard unless `copyContent` is provided.",
			type: {
				name: "string",
				required: true
			}
		},
		isMultiLine: {
			description: "Flag to indicate if the content is multiline",
			type: "boolean"
		},
		customContentClass: {
			description: "Custom CSS class for the content",
			type: "string"
		},
		showBtnText: {
			description: "Flag to show text on the copy button",
			type: "boolean"
		},
		textPath: {
			description: "Hint translation text. Defaults to `fs.common.copy(Copy)`",
			type: "string"
		},
		toolTipPosition: {
			description: "Position of tooltip. Defaults to `top`",
			type: "select",
			options: [
				"top",
				"right",
				"bottom",
				"left",
				"top-left",
				"top-right",
				"bottom-left",
				"bottom-right"
			]
		}
	}
};

export const NoCopyButtonText = {
	args: {
		contentHeading: "Custom Class Heading",
		content: "This is custom class content.",
		isMultiLine: false,
		showBtnText: false,
		customContentClass: "",
		textPath: "fs.common.copy_url",
		toolTipPosition: "top",
		type: "button"
	},
	render: (
		args,
		{
			globals: {
				loadTranslations
			}
		}
	) => {
		return {
			template: hbs`
                {{#if this.translationsLoaded}}
                                    <UiComponents::FormFieldCopy
                                            @contentHeading={{this.contentHeading}}
                                            @content={{this.content}}
                                            @showBtnText={{this.showBtnText}}
                                            @customContentClass={{this.customContentClass}}
                                            @textPath={{this.textPath}}
                                            @isMultiLine={{this.isMultiLine}}
                                            @toolTipPosition={{this.toolTipPosition}}	/>
                {{/if}}
              `,
			context: {
				...args,
				loadTranslations: loadTranslations()
			}
		};
	},
	name: "No Copy button Text",
	argTypes: {
		contentHeading: {
			description: "Heading for the content section",
			type: {
				name: "string",
				required: false
			}
		},
		content: {
			description: "Content that needs to be displayed. This content will be copied to the clipboard unless `copyContent` is provided.",
			type: {
				name: "string",
				required: true
			}
		},
		isMultiLine: {
			description: "Flag to indicate if the content is multiline",
			type: "boolean"
		},
		customContentClass: {
			description: "Custom CSS class for the content",
			type: "string"
		},
		showBtnText: {
			description: "Flag to show text on the copy button",
			type: "boolean"
		},
		textPath: {
			description: "Hint translation text. Defaults to `fs.common.copy(Copy)`",
			type: "string"
		},
		toolTipPosition: {
			description: "Position of tooltip. Defaults to `top`",
			type: "select",
			options: [
				"top",
				"right",
				"bottom",
				"left",
				"top-left",
				"top-right",
				"bottom-left",
				"bottom-right"
			]
		}
	}
};

export const DifferentCopyContent = {
    args: {
        contentHeading: "Default Heading",
        content: "This is the default content. It can be copied to the clipboard.",
        isMultiLine: false,
        showBtnText: true,
        customContentClass: "",
        textPath: "fs.common.copy",
        toolTipPosition: "top",
        type: "button",
        copyContent: "Content to be Copied is different from displayContent"
    },
    render:(
        args,
        {
            globals: {
                loadTranslations
            }
        }
    ) => {
        return {
            template: hbs`
                {{#if this.translationsLoaded}}
                                    <UiComponents::FormFieldCopy
                                            @contentHeading={{this.contentHeading}}
                                            @content={{this.content}}
                                            @showBtnText={{this.showBtnText}}
                                            @customContentClass={{this.customContentClass}}
                                            @textPath={{this.textPath}}
                                            @isMultiLine={{this.isMultiLine}}
                                            @toolTipPosition={{this.toolTipPosition}}
                                            @copyContent={{this.copyContent}}	/>
                {{/if}}
              `,
            context:{
                ...args,
                loadTranslations: loadTranslations()
            }
        };
    },
    name:"Separate Copy Content Text",
    argTypes:{
        contentHeading: {
            description: "Heading for the content section",
            type:{
                name: "string",
                required: false
            }
        },
        content:{
            description: "Content that needs to be displayed. This content will be copied to the clipboard unless `copyContent` is provided.",
            type:{
                name: "string",
                required: true
            }
        },
        isMultiLine:{
            description: "Flag to indicate if the content is multiline",
            type: "boolean"
        },
        customContentClass:{
            description: "Custom CSS class for the content",
            type: "string"
        },
        showBtnText:{
            description: "Flag to show text on the copy button",
            type: "boolean"
        },
        textPath:{
            description: "Hint translation text. Defaults to `fs.common.copy(Copy)`",
            type: "string"
        },
        copyContent:{
            description: "Content that will be copied to the clipboard. This should be provided only if the copy content should be different from the displayed content.",
            type:{
                name: "string",
                required: false
            }
        },
        toolTipPosition:{
            description: "Position of tooltip. Defaults to `top`",
            type: "select",
            options:[
                "top",
                "right",
                "bottom",
                "left",
                "top-left",
                "top-right",
                "bottom-left",
                "bottom-right"
            ]
        }
    }
};
