# Common entry points. Run `make help` to list them.

.DEFAULT_GOAL := help

.PHONY: help check test audit

help: ## 타깃 목록
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{ printf "  %-8s %s\n", $$1, $$2 }'
	@printf '\n설치와 적용은 ./devsetup help를 참고하세요.\n'

check: ## 저장소 전체 검사 (문법, 민감 정보, 회귀 테스트)
	./tooling/scripts/check.sh

audit: ## 전체 Git 이력의 민감 정보 검사 (공개 전환 전)
	./tooling/scripts/scan-sensitive.sh --history

test: ## 모든 회귀 테스트
	@for t in tooling/tests/*_test.sh; do echo "== $$t"; "$$t" || exit 1; done; echo "all tests passed"
