
#include <chrono>
#include <ctime>
#include <iomanip>
#include <sstream>

#include <yaml-cpp/yaml.h>
#include <rclcpp/rclcpp.hpp>

#include "unitree_lowlevel/lowlevel_controller.h"
#include <logger/CsvLogger.h>

namespace {

std::string datedLogPath(const std::string& directory) {
  const auto now = std::chrono::system_clock::now();
  const std::time_t now_time = std::chrono::system_clock::to_time_t(now);
  std::tm local_time{};
  localtime_r(&now_time, &local_time);

  std::ostringstream filename;
  filename << "data_" << std::put_time(&local_time, "%Y-%m-%d_%H-%M-%S")
           << ".csv";
  return directory + filename.str();
}

}  // namespace

int main(int argc, char* argv[]) {
  rclcpp::init(argc, argv);

  if (argc < 3) {
    std::cout << "Usage: " << argv[0] << " networkInterface configFile\n";
    rclcpp::shutdown();
    return -1;
  }

  std::cout << "WARNING: Make sure the robot is hung up or lying on the ground.\n"
            << "Press Enter to continue..." << std::endl;
  std::cin.ignore();

  const std::string configFile = argv[2];
  std::cout << "[unitree_lowlevel_node] Load config from " << configFile << std::endl;

  YAML::Node configNode = YAML::LoadFile(configFile);

  const std::string log_directory =
      legged_base::getEnv("WORKSPACE") + "/" +
      configNode["log_path"].as<std::string>();
  const std::string log_path = datedLogPath(log_directory);

  CsvLogger& csvLogger = CsvLogger::getInstance();
  csvLogger.setCsvPath(log_path);
  csvLogger.init();

  auto lowlevel_node = std::make_shared<LowLevelController>();

  rclcpp::executors::MultiThreadedExecutor exec;
  exec.add_node(lowlevel_node);

  lowlevel_node->start(configFile);

  exec.spin();

  rclcpp::shutdown();
  csvLogger.save();
  return 0;
}
