#!/bin/bash

# Default build type is Release
ROS_DISTRO="${1:-humble}"
BUILD_TYPE="${2:-Release}"

echo "Building with ROS_DISTRO=$ROS_DISTRO and CMAKE_BUILD_TYPE=$BUILD_TYPE"

# Get project root directory
PROJECT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"/../../../
echo "Project directory: $PROJECT_DIR"
mkdir -p $PROJECT_DIR/lib
mkdir -p $PROJECT_DIR/src

# Clone repos
vcs import $PROJECT_DIR/lib < $PROJECT_DIR/src/unitree_lowlevel/scripts/lib.repos --debug -w $(nproc)
vcs import $PROJECT_DIR/src < $PROJECT_DIR/src/unitree_lowlevel/scripts/src.repos --debug -w $(nproc)

# Checkout correct ROS distro branches
cd $PROJECT_DIR/lib/rmw_cyclonedds
git checkout $ROS_DISTRO

# unitree_sdk2
cd $PROJECT_DIR/lib/unitree_sdk2
mkdir -p build
cd build
cmake .. -DCMAKE_INSTALL_PREFIX=/opt/unitree_robotics
make -j$(nproc)
sudo make install

# legged_base
cd $PROJECT_DIR
source /opt/ros/$ROS_DISTRO/setup.bash
colcon build --packages-up-to legged_base --cmake-args \
    -DPython3_EXECUTABLE=/usr/bin/python3
source install/setup.bash

# Prepare the MuJoCo distribution expected by the native ROS 2 package.
MUJOCO_VERSION="3.3.6"
MUJOCO_ROOT="${HOME}/.mujoco"
MUJOCO_DIR="${MUJOCO_ROOT}/mujoco-${MUJOCO_VERSION}"
MUJOCO_ARCHIVE="${MUJOCO_ROOT}/mujoco-${MUJOCO_VERSION}-linux-$(uname -m).tar.gz"
mkdir -p "${MUJOCO_ROOT}"
if [[ ! -d "${MUJOCO_DIR}" ]]; then
    wget "https://github.com/google-deepmind/mujoco/releases/download/${MUJOCO_VERSION}/mujoco-${MUJOCO_VERSION}-linux-$(uname -m).tar.gz" \
        -O "${MUJOCO_ARCHIVE}"
    tar -xf "${MUJOCO_ARCHIVE}" -C "${MUJOCO_ROOT}"
fi
MUJOCO_LINK="${PROJECT_DIR}/src/unitree_mujoco/simulate/mujoco"
if [[ -e "${MUJOCO_LINK}" && ! -L "${MUJOCO_LINK}" ]]; then
    echo "${MUJOCO_LINK} exists and is not a symlink; remove it or point it to MuJoCo ${MUJOCO_VERSION}." >&2
    exit 1
fi
ln -sfn "${MUJOCO_DIR}" "${MUJOCO_LINK}"

# Build ROS 2 packages, including the native MuJoCo simulator.
cd $PROJECT_DIR
source /opt/ros/$ROS_DISTRO/setup.bash
colcon build --symlink-install --packages-up-to unitree_mujoco --cmake-args \
    -DCMAKE_BUILD_TYPE=$BUILD_TYPE \
    -DPython3_EXECUTABLE=/usr/bin/python3
source install/setup.bash
colcon build --packages-up-to unitree_lowlevel --cmake-args \
    -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
    -DCMAKE_BUILD_TYPE=$BUILD_TYPE \
    -DPython3_EXECUTABLE=/usr/bin/python3
