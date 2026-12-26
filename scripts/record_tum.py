#!/usr/bin/env python3
"""Subscribe to a nav_msgs/msg/Odometry topic and write poses in TUM format.

Usage:
  python3 record_tum.py --topic /odometry --out results/vins_stereo_imu.tum
"""
import argparse
import signal
import sys
import rclpy
from rclpy.node import Node
from nav_msgs.msg import Odometry


class TumRecorder(Node):
    def __init__(self, topic: str, out_path: str):
        super().__init__("tum_recorder")
        self.out_path = out_path
        self.fp = open(out_path, "w")
        self.count = 0
        self.sub = self.create_subscription(Odometry, topic, self.cb, 50)
        self.get_logger().info(f"Recording {topic} -> {out_path} (Ctrl-C to stop)")

    def cb(self, msg: Odometry):
        t = msg.header.stamp.sec + msg.header.stamp.nanosec * 1e-9
        p = msg.pose.pose.position
        q = msg.pose.pose.orientation
        self.fp.write(
            f"{t:.9f} {p.x:.9f} {p.y:.9f} {p.z:.9f} "
            f"{q.x:.9f} {q.y:.9f} {q.z:.9f} {q.w:.9f}\n"
        )
        self.count += 1
        if self.count % 100 == 0:
            self.fp.flush()
            self.get_logger().info(f"Recorded {self.count} poses")

    def close(self):
        self.fp.flush()
        self.fp.close()
        self.get_logger().info(f"Saved {self.count} poses to {self.out_path}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--topic", default="/odometry")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    rclpy.init()
    node = TumRecorder(args.topic, args.out)

    def _stop(_sig, _frame):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, _stop)
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.close()
        node.destroy_node()
        if rclpy.ok():
            rclpy.shutdown()


if __name__ == "__main__":
    main()
