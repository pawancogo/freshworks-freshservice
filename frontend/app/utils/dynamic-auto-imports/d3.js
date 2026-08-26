/* 
    Dynamically import d3 plugins
    We can import only the required plugins separately to reduce the chunk file sizes
*/
async function dynamicImportD3(...pluginArray) {

    /* 
        Dynamically import the individual plugins
        The network call will be triggered in parallel and we will combine the plugins 
        into the D3 object
    */

    const pluginAsyncCalls = pluginArray.map(pluginName => {
        return dynamicImportD3Plugins(pluginName);
    });

    // wait until all promises are resolved
    return Promise.all(pluginAsyncCalls).then(plugins => {
        return Object.assign({}, ...plugins);
    });
}

/* 
    Here we need to use a switch condition instead of direct string manipulation as
    dynamic auto import needs the argument as a string literal to prepare the chunk files
    during build
    ref: https://github.com/ef4/ember-auto-import/issues/97
*/

function dynamicImportD3Plugins(pluginName) {

    let pluginImport;

    switch(pluginName) {
        case 'zoom':
            pluginImport = import('d3-zoom');
            break;
        case 'drag':
            pluginImport = import('d3-drag');
            break;
        case 'selection':
            pluginImport = import('d3-selection');
            break;
        case 'hierarchy':
            pluginImport = import('d3-hierarchy');
            break;
        case 'shape':
            pluginImport = import('d3-shape');
            break;
    }

    return pluginImport;
}

export {
    dynamicImportD3
};

