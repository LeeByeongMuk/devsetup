# Common entry points. Run `make help` to list them.

.DEFAULT_GOAL := help

.PHONY: help check test

help: ## 타깃 목록
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{ printf "  %-8s %s\n", $$1, $$2 }'
	@printf '\n설치와 적용은 ./devsetup help를 참고하세요.\n'

check: ## 저장소 전체 검사 (문법, 민감 정보, 회귀 테스트)
	BASH_ENV= ./tooling/scripts/check.sh

# Keep the old test entry point on the same checks as CI.
test: check
