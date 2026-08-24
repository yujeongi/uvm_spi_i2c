# UVM SPI & I2C Verification

SystemVerilog로 구현한 SPI/I2C 통신 모듈과 검증 환경입니다. SPI Master/Slave의 양방향 데이터 전송은 UVM 기반 랜덤 테스트와 기능 커버리지로 검증하며, I2C Master/Slave는 직접 작성한 테스트벤치로 Write/Read 시나리오를 확인합니다.

## 주요 내용

### SPI

- 8-bit SPI Master/Slave 전이중 통신
- `CPOL`, `CPHA` 및 clock divider 입력 지원
- Master/Slave FPGA 구현용 top module과 Basys 3 XDC 파일
- UVM sequence, driver, monitor, scoreboard, coverage, environment, test 구성
- Master → Slave와 Slave → Master 데이터를 scoreboard에서 비교
- 송신 데이터 범위, clock divider 및 cross coverage 수집

### I2C

- I2C Master/Slave RTL 구현
- Start, Write, Read, Stop 명령 처리
- 7-bit Slave Address `0x50`
- Open-drain 방식의 SDA 연결(`tri1`)
- Master Write 및 Repeated Start 기반 Read 시나리오 테스트벤치

## 프로젝트 구조

```text
uvm_spi_i2c/
├── SPI/
│   ├── spi_master.sv       # SPI Master RTL
│   ├── spi_slave.sv        # SPI Slave RTL
│   ├── top_master.sv       # Master 보드 top module
│   ├── top_slave.sv        # Slave 보드 top module
│   ├── ip_master.sv        # Master 측 입출력 보조 로직
│   ├── ip_slave.sv         # Slave 측 입출력 보조 로직
│   ├── tb_spi.sv           # SPI UVM 테스트벤치
│   ├── basys3_master.xdc   # Master 보드 핀 제약
│   └── basys3_slave.xdc    # Slave 보드 핀 제약
└── I2C/
    ├── I2C_Master_top.sv   # I2C Master top 및 RTL
    ├── I2C_Slave_top.sv    # I2C Slave top 및 RTL
    ├── I2C_top.sv          # Master/Slave 통합 모듈
    └── tb_i2c_top.sv       # I2C 시나리오 테스트벤치
```

## SPI UVM 검증 구조

```text
spi_random_test
       ↓
spi_random_seq → sequencer → driver → DUT
                                      ↓
                                  monitor
                                  ↙     ↘
                         scoreboard     coverage
```

랜덤 시퀀스는 100~500회의 transaction을 생성하며 다음 값들을 무작위로 적용합니다.

- Master/Slave TX data: `8'h00`~`8'hFF`
- Clock divider: `2`, `4`, `8`, `16`, `32`, `64`

Scoreboard는 양방향 전송 결과를 비교하고 최종 pass/fail 횟수를 출력합니다. Coverage는 송신 데이터 구간, clock divider 구간, Master/Slave 데이터 조합 및 데이터/속도 조합을 측정합니다.

## I2C 테스트 시나리오

`tb_i2c_top.sv`는 다음 순서로 통신을 수행합니다.

1. Start condition 발생
2. Slave Address `0x50`에 Write 요청 (`8'hA0`)
3. 데이터 `8'h55` 전송
4. Repeated Start 발생
5. 동일 주소에 Read 요청 (`8'hA1`)
6. Slave 데이터 `8'hAA` 수신
7. Stop condition 발생

## 개발 및 실행 환경

- SystemVerilog
- UVM
- UVM을 지원하는 HDL simulator
- AMD Xilinx Vivado (FPGA 합성/구현)
- Basys 3 FPGA board

### I2C simulation

아래 파일을 simulator 프로젝트에 추가하고 `tb_i2c_top`을 simulation top으로 설정합니다.

```text
I2C/I2C_Master_top.sv
I2C/I2C_Slave_top.sv
I2C/I2C_top.sv
I2C/tb_i2c_top.sv
```

### SPI UVM simulation

SPI RTL과 `SPI/tb_spi.sv`를 UVM 지원 simulator에서 컴파일하고 `tb_top`을 simulation top으로 설정합니다. 테스트 이름은 `spi_random_test`입니다.

## 참고 사항

- `SPI/tb_spi.sv`는 DUT로 `top_spi` 모듈을 인스턴스화하지만 현재 소스에는 해당 통합 모듈 정의가 포함되어 있지 않습니다. UVM simulation 전 `spi_master`와 `spi_slave`를 연결하는 `top_spi` 모듈을 추가해야 합니다.
- SPI testbench는 FSDB dump system task를 사용합니다. FSDB를 지원하지 않는 simulator에서는 해당 dump 구문을 제거하거나 simulator에 맞는 waveform dump 형식으로 변경해야 합니다.
- XDC 파일의 핀 설정은 실제 사용하는 보드와 연결 구성에 맞게 확인해 주세요.
- 라이선스 파일은 현재 포함되어 있지 않습니다.
