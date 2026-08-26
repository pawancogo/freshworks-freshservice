function buildDataTestSelector(prefix = '', name, childSelector = '') {
    let selector = `[data-test-field-name="${name}"]`;
    if(prefix)
        selector = prefix + ' ' + selector;
    if(childSelector)
        selector = selector + ' ' + childSelector;

    return selector;
}


// extracted from frontend/tests/integration/components/admin/module-workspaces/edit/component-test.js
// image util
/**
 * Creates an image blob with the specified width and height.
 *
 * @param {number} width - The width of the image.
 * @param {number} height - The height of the image.
 * @returns {Promise<Blob>} A promise that resolves to the created image blob.
 */
async function createImageBlob(width, height) {
    const dataURL = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAUA' +
        'AAAFCAYAAACNbyblAAAAHElEQVQI12P4' +
        '//8/w38GIAXDIBKE0DHxgljNBAAO' +
        '9TXL0Y4OHwAAAABJRU5ErkJggg==';

    const dataURLtoFile = async (dataurl, filename, width, height) => {
        return new Promise((resolve, reject) => {
            let img = new Image();
            img.onload = function() {
                let canvas = document.createElement('canvas');
                canvas.width = width;
                canvas.height = height;
                let ctx = canvas.getContext('2d');
                ctx.drawImage(img, 0, 0, width, height);
                canvas.toBlob((blob) => { resolve(blob); }, 'image/png');
            };
            img.onerror = reject;
            img.src = dataurl;
        });
    }

    let file = await dataURLtoFile(dataURL, 'test-image.png', width, height);
    return file;
}

export {
    buildDataTestSelector,
    createImageBlob
}