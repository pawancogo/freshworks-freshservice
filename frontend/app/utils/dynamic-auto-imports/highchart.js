/*
  @param includeModules
  type: Array

  Pass array of strings to load the highcharts modules

  Note: Please add the module string in the if block whenever needed.
*/

export default function (includeModules) {

   /*
        Remove the highchart reference from legacy.
        This is needed as trying to load the ember version of Highcharts will throw
        error if Highcharts is already present in Windows object.
    */

    window.Highcharts = null;

    let arrPromises = [];
    includeModules = includeModules || [];

    let defaultImport = import('highcharts');
    arrPromises.push(defaultImport);

    /*
      Using if condition and importing by hardcoded string because
      ember-auto-import only supports dynamic import() with a string literal argument for security
      Ref: https://github.com/ef4/ember-auto-import/issues/97
    */
    includeModules.forEach((module) => {
      let moduleImport;
      if(module === 'exporting') {
        moduleImport = import('highcharts/modules/exporting');
      }
      else if(module === 'export-data') {
        moduleImport = import('highcharts/modules/export-data');
      }
      else if(module === 'accessibility') {
        moduleImport = import('highcharts/modules/accessibility');
      }
      arrPromises.push(moduleImport);
    })

  return Promise.all(arrPromises).then((highChartModules) => {
    let Highcharts = highChartModules.shift().default;
    highChartModules.forEach((module) => module.default(Highcharts));

    /*
        Set Highcharts imported through auto-import to window object
        This is required as ember-highcharts uses the Highcharts present in
        Windows object
    */
    window.Highcharts = Highcharts;
  });
}
