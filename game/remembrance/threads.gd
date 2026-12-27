extends RefCounted
# Work on threads beside the game, and how to wait for its end without standing still for good: a thread that asks the graphics for something, for example what a shader
# wants to know, gets its answer from the main thread and stands until then. If the main thread did nothing but wait for the thread, the game would never go on.
# One thing cannot be answered here, only by the next picture: a thread that loads the file of a shader. So nobody does that, see SHADERS in kit.gd.
static var over := false  # the quest is closing: what has not begun yet is left out


static func begin(jobs: Array[Callable]) -> int:  # all of them at the same time. Gives the number for finish_group()
	over = false
	return WorkerThreadPool.add_group_task(func(i: int) -> void: _one(jobs[i]), jobs.size())


static func _one(job: Callable) -> void:
	if not over:
		job.call()


static func finish(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		_answer()
	WorkerThreadPool.wait_for_task_completion(task)


static func finish_group(group: int) -> void:
	while not WorkerThreadPool.is_group_task_completed(group):
		_answer()
	WorkerThreadPool.wait_for_group_task_completion(group)


static func _answer() -> void:
	RenderingServer.force_sync()
	OS.delay_usec(100)
