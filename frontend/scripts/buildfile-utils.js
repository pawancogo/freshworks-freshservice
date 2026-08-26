let fs = require('fs');
let path = require('path');

module.exports = {
  walkDir :  function(dir, callback) {
    fs.readdirSync(dir).forEach( f => {
      let dirPath = path.join(dir, f);
      let isDirectory = fs.statSync(dirPath).isDirectory();
      isDirectory ? this.walkDir(dirPath, callback) : callback(path.join(dir, f));
    });
  }
};