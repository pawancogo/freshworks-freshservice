export default function (includeModule) {
  window.gridstackInstance = null;
  let arrPromises = [];
  let defaultImport = import('gridstack');

  arrPromises.push(defaultImport);

  if (includeModule === 'drag-drop') {
    arrPromises.push(import('gridstack/dist/h5/gridstack-dd-native'));
  }

  return Promise.all(arrPromises).then((gridStackModules) => {
    return gridStackModules;
  });
}
