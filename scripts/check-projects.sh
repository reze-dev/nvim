#!/bin/sh
set -eu

: "${PYTEST_VENV:?Set PYTEST_VENV to a virtual environment with pytest}"
: "${GTEST_SOURCE:?Set GTEST_SOURCE to a GoogleTest source checkout}"
config=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export XDG_STATE_HOME="$fixture/state" XDG_CACHE_HOME="$fixture/cache" NVIM_SMOKE_CONFIG="$config"
mkdir -p "$fixture/pytest" "$fixture/cmake" "$fixture/gtest"

run() {
  (
    cd "$fixture/$1"
    NVIM_SMOKE_ACTION="$1" timeout 45s nvim --headless -i NONE "$2" \
      '+lua dofile(vim.env.NVIM_SMOKE_CONFIG .. "/scripts/project-smoke.lua")'
  )
}

ln -s "$PYTEST_VENV" "$fixture/pytest/.venv"
touch "$fixture/pytest/pyproject.toml"
printf '{"concurrent":["sleep","10"]}\n' > "$fixture/pytest/.nvim-tasks.json"
cat > "$fixture/pytest/test_sample.py" <<'PY'
def test_ok():
    assert 2 + 2 == 4
    import time
    time.sleep(0.5)

def test_other():
    assert False
PY
run pytest test_sample.py

cat > "$fixture/cmake/CMakeLists.txt" <<'CMAKE'
cmake_minimum_required(VERSION 3.20)
project(smoke LANGUAGES C)
enable_testing()
add_executable(sample main.c)
add_test(NAME sample COMMAND sample)
CMAKE
cat > "$fixture/cmake/CMakePresets.json" <<'JSON'
{"version":3,"configurePresets":[{"name":"debug","generator":"Ninja","binaryDir":"${sourceDir}/out/debug","cacheVariables":{"CMAKE_BUILD_TYPE":"Debug"}}],"buildPresets":[{"name":"debug","configurePreset":"debug"}]}
JSON
printf 'int main(void) { return 0; }\n' > "$fixture/cmake/main.c"
printf '{"test":["ctest","--test-dir","out/debug","--output-on-failure"]}\n' > "$fixture/cmake/.nvim-tasks.json"
run cmake main.c

cat > "$fixture/gtest/CMakeLists.txt" <<'CMAKE'
cmake_minimum_required(VERSION 3.20)
project(nvim_gtest LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
enable_testing()
add_subdirectory("${GTEST_SOURCE}" googletest EXCLUDE_FROM_ALL)
add_executable(sample sample_test.cpp)
target_link_libraries(sample PRIVATE GTest::gtest_main)
include(GoogleTest)
gtest_discover_tests(sample)
CMAKE
printf '#include <gtest/gtest.h>\n\nTEST(Fixture, Square) {\n  int value = 41;\n  EXPECT_EQ(value + 1, 42);\n}\n' > "$fixture/gtest/sample_test.cpp"
cmake -S "$fixture/gtest" -B "$fixture/gtest/build" -G Ninja \
  -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DGTEST_SOURCE="$GTEST_SOURCE" -DCMAKE_BUILD_TYPE=Debug
ln -s build/compile_commands.json "$fixture/gtest/compile_commands.json"
run gtest sample_test.cpp
