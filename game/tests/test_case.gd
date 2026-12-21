# test_case.gd
# Base class for tests. Methods named test_* are run by tests/run_tests.gd; they may await.
class_name TestCase
extends Node

var failures: Array[String] = []
var current_test := ""
var checks_made := 0  # a test that crashes before its first check is reported as failed

func check(condition: bool, message: String) -> void:
	checks_made += 1
	if not condition:
		failures.append("%s: %s" % [current_test, message])

func check_eq(actual, expected, message: String = "") -> void:
	checks_made += 1
	if actual != expected:
		failures.append("%s: %s expected %s, got %s" % [current_test, message, str(expected), str(actual)])

## Waits for n physics frames.
func frames(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame

## Waits for n process (idle) frames; use this for code that runs in _process.
func idle_frames(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame

## Optional per-test setup and cleanup.
func before_each() -> void:
	pass

func after_each() -> void:
	pass
