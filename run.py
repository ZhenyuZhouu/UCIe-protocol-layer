from vunit import VUnit
from os.path import join, dirname

vu = VUnit.from_argv()

lib = vu.add_library("lib")

root = dirname(__file__)

# ==========================================
# 【核心修复】手动找到 VUnit 的源码位置
# ==========================================
import vunit
# 获取 vunit 安装目录 (例如 D:\Python\Lib\site-packages\vunit)
vunit_install_dir = dirname(vunit.__file__)
# 拼接出 vunit_pkg.sv 的绝对路径
vunit_pkg_path = join(vunit_install_dir, "verilog", "vunit_pkg.sv")

print(f"正在手动添加 VUnit 核心包: {vunit_pkg_path}")

# 把 VUnit 核心包当作你自己的源码加入编译列表
# 注意：一定要最先添加它！
lib.add_source_files(vunit_pkg_path)

lib.add_source_files(join(root, "ucie_pkg.sv"))
lib.add_source_files(join(root, "FIFO.sv"))
lib.add_source_files(join(root, "pcie_protocol_engine.sv"))
lib.add_source_files(join(root, "tb_pcie_engine.sv"))

vu.main()