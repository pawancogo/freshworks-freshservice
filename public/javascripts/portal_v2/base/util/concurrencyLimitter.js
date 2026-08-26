/**
 * @class Concurrently
 * @classdesc Limit concurrent executions of asynchronous tasks
 * @param {Number} tasksLimit 
 * @returns {Promise[]}
 * @private - tasksQueue, tasksLimit, tasksActiveCount, updateQueue, executeTasks
 * @public - pushTask, pushMultipleTasks, registerTask 
 * @example
 * var asyncTasks = [()=>Promise, ()=>Promise...]
 * var limitter = new Concurrently(3)
 * var limittedTasks = limitter.pushMultipleTasks(asyncTasks)
 * Promise.all(limittedTasks).then(data=>{}).catch(err=>{});
 * @see {@link https://www.freecodecamp.org/news/how-to-limit-concurrent-operations-in-javascript-b57d7b80d573/}
 */
var Concurrently = function(limit){
    
    if(!(this instanceof Concurrently)){
        return new Concurrently(limit);
    }

    if (typeof limit !== 'number' || limit < 0) {
        throw new Error('Limit should be a number and cannot be lower than 0.');
    }
    var tasksLimit = limit;
    var tasksActiveCount = 0;
    var tasksQueue = [];
    
    var executeTasks = function() {
        while (tasksQueue.length && tasksActiveCount < tasksLimit) {
          var task = tasksQueue[0];
          tasksQueue = tasksQueue.slice(1);
          tasksActiveCount += 1;
        
          task()
            .then(function(result){
                return result;
            })
            .catch(function(error) {
                throw error;
            })
            .finally(function() {
                tasksActiveCount -= 1;
                executeTasks();
            });
        }
    }
    var updateQueue = function(task){
        tasksQueue = tasksQueue.concat(task);
        executeTasks();
    };

    this.registerTask = function(task) {
        updateQueue(task);
    };
}

Concurrently.prototype = {
    //To push 1 task to the queue
    pushTask: function(task){
        return new Promise(function(resolve, reject){
            this.registerTask(function(){
                return task()
                        .then(resolve)
                        .catch(reject)
            })
        }.bind(this))
    },
    //To push an array of tasks to the queue
    pushMultipleTasks: function(tasksArr){
        return tasksArr.map(function(task){
            return this.pushTask(task);
        }.bind(this))
    }
}