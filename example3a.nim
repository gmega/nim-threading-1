# Example 3a: Caveats of relying on closure iterator scoping.

import concurrency/atomics
import os
import osproc
import random

import pkg/chronos
import pkg/chronos/threadsync
import pkg/taskpools

let
  pool = Taskpool.new(numThreads = countProcessors())

type Task = object
  signal: ThreadSignalPtr
  # Nimbus uses Atomic so I use Atomic. :-)
  success: Atomic[bool]

proc timeSensitiveTask() {.async.} =
  const deadline = 2.seconds
  while true:
    var start = Moment.now()
    await sleepAsync(1.seconds)
    if (Moment.now() - start) >= deadline:
      echo "Deadline missed!"
    else:
      echo "Deadline met!"

proc blockingTask(task: ptr Task) =
  sleep(2000)
  echo "Blocking task finished."
  task[].success.store(rand(1.0) >= 0.5)

  defer:
    let res = task[].signal.fireSync()
    if res.isErr:
      echo "Error firing signal."

proc main() {.async: (raises: [Exception]).} =
  asyncSpawn timeSensitiveTask()
  while true:
    var
      task = Task(
        signal: ThreadSignalPtr.new().get()
      )
      taskPtr = addr task
    pool.spawn blockingTask(taskPtr)
    await taskPtr[].signal.wait()

#    echo task.success.load()
    GC_fullCollect()

    if taskPtr[].success.load():
      echo "Task succeeded!"
    else:
      echo "Task failed!"

waitFor main()