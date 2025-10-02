# Example 5: Using more modern move semantics.
#   NOTE: this example is very likely completely wrong. :-)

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
  input*: seq[int]
  output*: Isolated[seq[int]]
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

proc inner(task: ptr Task) =
  var output: seq[int]

  for value in task[].input:
    output.add(value * 2)

  task[].output = isolate(output)

  echo "Blocking task finished."
  task[].success.store(rand(1.0) >= 0.5)

proc blockingTask(task: ptr Task) =
  sleep(2000)

  inner(task)

  defer:
    try:
      GC_fullCollect()
      echo "Garbage collector ran."
    except: # Don't do this at home!
      echo "GC_fullCollect failed."

    let res = task[].signal.fireSync()
    if res.isErr:
      echo "Error firing signal."

proc main(input: seq[int]) {.async: (raises: [Exception]).} =
  asyncSpawn timeSensitiveTask()
  while true:
    var
      task = Task(
        signal: ThreadSignalPtr.new().get(),
        input: input,
      )

    pool.spawn blockingTask(addr task)
    await task.signal.wait()

    if task.success.load():
      echo "Task succeeded! Result is:"
      let output = extract(task.output)
      echo "main addr: ", cast[int](addr output)
      echo output
    else:
      echo "Task failed!"

var input = @[1, 2, 3, 4, 5]

waitFor main(input)