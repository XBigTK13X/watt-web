#!/usr/bin/env python3
import os
import subprocess
import sys
import tempfile


def parse_test_output(output_text):
	passed_count = 0
	failures = []
	pending_logs = []
	suite_finished = False

	for raw_line in output_text.splitlines():
		line_text = raw_line.rstrip("\r")
		if line_text.startswith("PASS: "):
			passed_count += 1
			pending_logs = []
		elif line_text.startswith("FAIL: "):
			failures.append((line_text, pending_logs))
			pending_logs = []
		else:
			if line_text.startswith("Headless suite finished with "):
				suite_finished = True
			elif line_text.strip():
				pending_logs.append(line_text)

	return passed_count, failures, suite_finished


def run_godot_tests(project_root):
	command = [
		"godot",
		"--headless",
		"--path",
		project_root,
		"testing/RunTests.tscn",
	]
	with tempfile.TemporaryDirectory(prefix="watt-web-tests-") as temp_data_dir:
		environment = os.environ.copy()
		environment["XDG_DATA_HOME"] = temp_data_dir
		return subprocess.run(
			command,
			cwd=project_root,
			env=environment,
			stdout=subprocess.PIPE,
			stderr=subprocess.STDOUT,
			text=True,
			encoding="utf-8",
			errors="replace",
		)


def main():
	project_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
	result = run_godot_tests(project_root)
	passed_count, failures, suite_finished = parse_test_output(result.stdout)
	failed_count = len(failures)
	total_count = passed_count + failed_count

	if total_count == 0 or not suite_finished:
		print(f"{passed_count}/{total_count} tests passed (test runner did not complete)")
		if result.stdout:
			print(result.stdout, file=sys.stderr)
		return result.returncode if result.returncode != 0 else 1

	print(f"{passed_count}/{total_count} tests passed")

	if failures:
		for failure_line, context_logs in failures:
			print(failure_line, file=sys.stderr)
			for log_line in context_logs:
				print(f"  {log_line}", file=sys.stderr)
		return 1

	if result.returncode != 0:
		if result.stdout:
			print(result.stdout, file=sys.stderr)
		return result.returncode

	return 0


if __name__ == "__main__":
	sys.exit(main())
