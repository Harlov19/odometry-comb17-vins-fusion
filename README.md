# Odometry Assignment — Combination 17 (cuVSLAM & VINS-Fusion)

Addis Ababa University — Introduction to Robotics and Intelligent Systems (Lecture 4, 2026)

- **Screen recording (`1 min 45 s`, 1080p H.264):** https://drive.google.com/file/d/160P5D3_FFMYodtSlpRCstl-C9EHH6fca/view?usp=sharing
- **Final report PDF:** `report/Comb17_Odometry_Report.pdf`

## Papers
- **Paper 7 — cuVSLAM (NVIDIA GPU):** A. Korovko, D. Slepichev, A. Efitorov, *et al.*, "cuVSLAM: CUDA accelerated visual odometry and mapping," *arXiv:2506.04359*, 2025.
  - Paper: https://arxiv.org/abs/2506.04359
  - ROS 2 Code: https://github.com/NVIDIA-ISAAC-ROS/isaac_ros_visual_slam
- **Paper 9 — VINS-Fusion:** T. Qin, J. Pan, S. Cao, and S. Shen, "A General Optimization-based Framework for Local Odometry Estimation with Multiple Sensors," *arXiv:1901.03638*, 2019.
  - Paper: https://arxiv.org/abs/1901.03638
  - ROS 2 Code: https://github.com/yangfuyuan/vins_fusion_ros2 (commit `0cdd0224b210ec40fdd951eca8a1973c18a7dc26`, patched for ROS 2 Jazzy + Ceres 2.2)

## Environment
- **OS:** Ubuntu 24.04.4 LTS (Noble Numbat)
- **ROS 2:** Jazzy Jalisco
- **CPU:** Intel Core i5-8365U @ 1.60 GHz (8 threads)
- **RAM:** 15 GiB
- **GPU:** Intel UHD Graphics 620 (integrated — no CUDA/NVIDIA GPU, so **VINS-Fusion** is replicated on CPU)
- **Libraries:** Eigen 3.4.0, OpenCV 4.6.0, Ceres Solver 2.2.0, `libgoogle-glog` 0.6.0
- **Python tools:** `evo` 1.38.3, `rosbags` 0.11.11

## Key Results — EuRoC MAV `V1_02_medium` (`75.89 m` GT)

| Mode | Playback | Paper Table I RMSE | Our ATE RMSE (`SE(3)`) | Our RPE RMSE ($\Delta=1\text{ m}$) | Aligned Poses |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **`stereo+imu`** *(Part 3)* | `1.0×` | 0.10 m | **0.1102 m** | **0.0600 m** | 597 |
| **`stereo+imu`** *(Part 6)* | `0.5×` | 0.10 m | **0.1136 m** | **0.0569 m** | 768 |
| **`mono+imu`** *(Part 6)* | `0.5×` | 0.09 m | **0.1256 m** | **0.0480 m** | 1,077 |
| **`stereo` (no IMU)** *(Part 6)* | `0.5×` | 0.23 m | **0.3655 m** | **0.1397 m** | 1,383 |

## Repository Structure
- `configs/` — EuRoC YAML configs, camera intrinsics, RViz config, and `vins_fusion_jazzy_ceres22.patch`
- `scripts/` — `download_and_convert_v1_02.sh`, `run_vins.sh`, `record_tum.py`, `eval_evo.sh`
- `results/` — Ground truth & estimated TUM trajectories, `evo` logs, and `.zip` result archives
- `plots/` — `evo` trajectory overlay, APE/RPE plots for all three modes, and `rviz_stereo_imu.png`
- `report/` — Technical report HTML source and final PDF (`Comb17_Odometry_Report.pdf`)

## Reproduction Steps

### 1. Install system & Python dependencies
```bash
sudo apt install -y libgoogle-glog-dev libceres-dev libeigen3-dev libopencv-dev
python3 -m venv ../.venv
../.venv/bin/pip install evo rosbags
```

### 2. Clone, patch, and build `vins_fusion_ros2` on ROS 2 Jazzy
```bash
mkdir -p ~/odometry_ws/src && cd ~/odometry_ws/src
git clone https://github.com/yangfuyuan/vins_fusion_ros2.git
cd vins_fusion_ros2
git checkout 0cdd0224b210ec40fdd951eca8a1973c18a7dc26
git apply /path/to/comb17-odometry/configs/vins_fusion_jazzy_ceres22.patch

source /opt/ros/jazzy/setup.bash
cd ~/odometry_ws
MAKEFLAGS="-j4" colcon build --symlink-install --cmake-args -DCMAKE_BUILD_TYPE=Release
```

### 3. Download EuRoC `V1_02_medium` and convert to ROS 2
```bash
./scripts/download_and_convert_v1_02.sh
```
*(Downloads only the 832 MB compressed stream from ETH Research Collection's `vicon_room1.zip`, verifies CRC32 `0x540b042f`, and runs `rosbags-convert`.)*

### 4. Run Part 3 & Part 6 and evaluate with `evo`
```bash
./scripts/run_vins.sh stereo_imu 1.0 && ./scripts/eval_evo.sh results/vins_stereo_imu.tum vins_stereo_imu
./scripts/run_vins.sh stereo_imu 0.5 stereo_imu_05x && ./scripts/eval_evo.sh results/vins_stereo_imu_05x.tum vins_stereo_imu_05x
./scripts/run_vins.sh mono_imu   0.5 && ./scripts/eval_evo.sh results/vins_mono_imu.tum   vins_mono_imu
./scripts/run_vins.sh stereo     0.5 && ./scripts/eval_evo.sh results/vins_stereo.tum     vins_stereo
```

### 5. Visualize in RViz (for screen recording)
Terminal 1:
```bash
source /opt/ros/jazzy/setup.bash && source ~/odometry_ws/install/setup.bash
export ROS_DOMAIN_ID=17
~/odometry_ws/install/vins_fusion_ros2/lib/vins_fusion_ros2/vins_fusion_ros2_node \
  --ros-args -p use_sim_time:=true \
  -p config_file:=$HOME/odometry_ws/src/vins_fusion_ros2/config/euroc/euroc_stereo_imu_config.yaml
```
Terminal 2:
```bash
source /opt/ros/jazzy/setup.bash
export ROS_DOMAIN_ID=17
rviz2 -d ~/odometry_ws/src/vins_fusion_ros2/config/vins_rviz_config.rviz --ros-args -p use_sim_time:=true
```
Terminal 3:
```bash
source /opt/ros/jazzy/setup.bash
export ROS_DOMAIN_ID=17
ros2 bag play ~/odometry_ws/datasets/euroc_v1_02_medium/V1_02_medium_ros2 \
  --clock --rate 1.0 --topics /cam0/image_raw /cam1/image_raw /imu0
```
