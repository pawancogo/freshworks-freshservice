import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions'; 

const base64Pdf = `JVBERi0xLjcKJb/3ov4KMSAwIG9iago8PCAvVHlwZSAvT2JqU3RtIC9MZW5ndGggMzU1IC9GaWx0ZXIgL0Z
                   sYXRlRGVjb2RlIC9OIDggL0ZpcnN0IDQ0ID4+CnN0cmVhbQp4nN1Sy27CMBC89yvmCAdwbAgkFYoEpHCgrV
                   BCValVD27iokhgo9ip4O9rJ6Q50C/oxcruzs5jFQYPI4wDjBEG8EH9ABOMpmNM4YcebDWiCDGZsrvZDOSRy
                   z16Qg5e0j7Ilu+FtvseEpDd5SRAltzwg9ojimr8UlXSgIFsilzj3So47KR+P9qdhua68aTymBuBXnzPPOZ7
                   jDLq2Ze+OcFS5VUmSvS2+ZdR6qCRxpt+pyaNkEaDeo2ndamqE+pRChKL7yITyXoBYqtdyaU+8VLI7NI6afB
                   RZG2IvOALdbaeHZcf+kOGYEyHIXPGt27PtNEToVVVZjaEk3o4m3VqXAZXrdOpvWXjJg3sQd2nU1hZszVi5Q
                   587bpBd5TbXPRf5Vo8gTyr8sgP7bTTIBkH/Qu4nNv+DbwFci1qA2RXHIUeJOrIpcXJTOWF/XXJayHnUhddI
                   60+Tc3lGH+Jaw7L+QNsI9sZZW5kc3RyZWFtCmVuZG9iagoxMCAwIG9iago8PCAvRmlsdGVyIC9GbGF0ZURl
                   Y29kZSAvTGVuZ3RoIDI2OCA+PgpzdHJlYW0KeJy11rtKBFEMBuD+PEXKGcF/czu3VtAFO3XAQiyEXcdtxN1
                   9f3AHQRFELMxJEUjzkQMJ2ScGL6+10okp9wyl5oKudNim+7P0mi6mtFrfVZqPiWmJw7wU2lfhdp1WV0LqND
                   0n7RVVqRaDK02b9DDQ+EjTdbqc0k3a/5H8pH4hLKMFE9wgPZQojZGDiazoUYQxqlPRDKsfxPSyO9JuPLfhS
                   G9Pow3zKDxsRx9I/pu3euK/6UF/mJcUTJx6kWDCFdljCXH0WMJbhQUTuS8plDCFBBPsyLGE1YLY7WXeYbGC
                   CmLnTruDg4lS4MGENbRgQgSaQwlphhJM5AIOJrRF31fCHH5fGVR/2OTv7xsj6mVuZHN0cmVhbQplbmRvYmo
                   KMTEgMCBvYmoKPDwgL0ZpbHRlciAvRmxhdGVEZWNvZGUgL0xlbmd0aCAxNzcgPj4Kc3RyZWFtCnictc87C8
                   JAEATgfn/FlneCm7u9dyuoYKceWIiFYIxpxCT/HyQIPhqx8Ga6aT6mA0VqTIw+oUKXHDFGqykx9jXsJnCFW
                   YZquQ3YDKBwbN+MQ3wNmyVUC41sMZ+BU6DAGLwhy5hPsBcoD5hXMM+whu5H8kl9IYyjWJhQkXQqSvioyBUm
                   HFMqRRhFwaJnRyY8iHxpB2zl1IgBb0dpRCO1ErW0AvnPuvGWwgf+/u8ObGaWLWVuZHN0cmVhbQplbmRvYmo
                   KMTIgMCBvYmoKPDwgL1R5cGUgL1hSZWYgL0xlbmd0aCAzOCAvRmlsdGVyIC9GbGF0ZURlY29kZSAvRGVjb2
                   RlUGFybXMgPDwgL0NvbHVtbnMgNCAvUHJlZGljdG9yIDEyID4+IC9XIFsgMSAyIDEgXSAvSW5mbyA0IDAgU
                   iAvUm9vdCAyIDAgUiAvU2l6ZSAxMyAvSUQgWzwyZmQzYTUzMGFkOTlhZDdmYzVlNTBhZGNmMjAwZDU0Nj48
                   NGUxMzMyMmE3MTJiMmFhMDcwZTA5ZTVjNjU0YTJiOWQ+XSA+PgpzdHJlYW0KeJxjYgACJkYGfhDxiYEJyGM
                   kQPxnvPqTiYEpBKiY8ScDAGCXBUMKZW5kc3RyZWFtCmVuZG9iagpzdGFydHhyZWYKMTA1OQolJUVPRgo=`;

export default {
    component: 'UiComponentsPdfViewer',
    parameters: {
        docs: {
            description: {
                component: 'This will be used to preview the pdf file'
            }
        }
    }
}

export const Default = {
    render: (args, { globals: { loadTranslations } }) => {
        return {
            template: hbs`<UiComponents::PdfViewer @url={{this.pdfUrl}} @afterPdfLoaded={{this.afterPdfLoaded}} @afterPdfFetchFailure={{this.afterPdfFetchFailure}}/>`,
            context: {
                ...args,
                loadTranslations: loadTranslations(),
            }
        };
    },

    name: 'Default',

    argTypes: {
        pdfUrl: {
            description: 'Url of the pdf',
            control: {
                type: 'object' // Allows both string (URL) and object (Base64)
            },
            table: {
                type: { summary: 'string | { data: string }' },
                defaultValue: { summary: 'URL' }
            }
        },
        afterPdfLoaded: {
            type: 'function',
            description: 'The action is triggered after the PDF is successfully fetched and loaded from the server.',
        },
        afterPdfFetchSuccess: {
            type: 'function',
            description: 'The action is triggered after the PDF is successfully fetched from the server.',
        },
        afterPdfFetchFailure: {
            type: 'function',
            description: 'The action is triggered when fetching the PDF from the server fails',
        },
    },

    /*
        Note: We are not using a PDF URL here because Pretender (used by Mirage) overrides the browser's fetch method and uses XMLHttpRequest, which disrupts the response handling.
        Additionally, XMLHttpRequest does not support ReadableStream, meaning the response lacks a body property, which is essential for proper PDF rendering.
        Due to these limitations, we went with an alternative approach.
     */
    args: {
        pdfUrl: {
            data: atob(base64Pdf)
        },
        afterPdfLoaded: () => action('PDF fetch and load success')(),
        afterPdfFetchFailure: () => action('PDF fetch failure')(),
    }
};

