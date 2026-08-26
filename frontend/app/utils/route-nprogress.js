/*
  @global: NProgress

  NProgress are using from the rails app nprogress.js, if we ran only the ember app it won't work.
*/

// eslint-disable-next-line no-undef
const nprogress = NProgress;

let routeProgress = {};

routeProgress.start = function() {
  nprogress.start();
}

routeProgress.done = function() {
  nprogress.done();
}

export default routeProgress;
