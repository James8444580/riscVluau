--!native
--!optimize 2
local Players = game:GetService("Players")
local program = require(script.Parent.Parent.Parent.Programs.tests.Converter.program)
local memory = require(script.Parent.Parent.Parent.Services.memory.memory)
local save = require(script.Parent.Parent.Parent.Services.save)
local busmodule = require(script.Parent.bus.bus)
local loader = require(script.Parent.loader)
local loadprogramchunks = require(script.Parent.loadprogramchunks)
local CPU = {}
local LOADDOOM = true
local PCBASE = 0x80000000

local TrapCauseEnum = {
	InstructionAddressMisaligned = 0,
	InstructionAccessFault = 1,
	IllegalInstruction = 2,
	Breakpoint = 3,

	LoadAddressMisaligned = 4,
	LoadAccessFault = 5,

	StoreAddressMisaligned = 6,
	StoreAccessFault = 7,
}
local storage, RAM_SIZE = memory.storage, memory.SIZE
local readu32, writeu32, readu8, writeu8 = buffer.readu32, buffer.writeu32, buffer.readu8, buffer.writeu8
local band = bit32.band
local bytetomask = {
	[1] = 0xFF,
	[2] = 0xFFFF,
	[4] = 0xFFFFFFFF,
}
local PrivilegeModeEnum = {
	U = 0, --User (Normal Application)
	S = 1, --Supervisor (kernel)
	M = 3, --Machine (firmware)
}
local function debugprint(...)
	if false then
		print(...)
	end
	return
end
local csrregistersdata = {
	[0x100] = { name = "sstatus", value = 0, writable = true },
	[0x104] = { name = "sie", value = 0, writable = true },
	[0x105] = { name = "stvec", value = 0, writable = true },
	[0x180] = { name = "satp", value = 0, writable = true },
	[0x106] = { name = "scounteren", value = 0, writable = true },
	[0x306] = { name = "mcounteren", value = 0, writable = true },

	[0xC00] = { name = "cycle", value = 0, writable = false },
	[0xC01] = { name = "time", value = 0, writable = false },
	[0xC02] = { name = "instret", value = 0, writable = false },
	[0xC80] = { name = "cycleh", value = 0, writable = false },
	[0xC81] = { name = "timeh", value = 0, writable = false },
	[0xC82] = { name = "instreth", value = 0, writable = false },

	[0xB00] = { name = "mcycle", value = 0, writable = true },
	[0xB02] = { name = "minstret", value = 0, writable = true },
	[0xB80] = { name = "mcycleh", value = 0, writable = true },
	[0xB82] = { name = "minstreth", value = 0, writable = true },
	[0x140] = { name = "sscratch", value = 0, writable = true },
	[0x141] = { name = "sepc", value = 0, writable = true },
	[0x142] = { name = "scause", value = 0, writable = true },
	[0x143] = { name = "stval", value = 0, writable = true },
	[0x144] = { name = "sip", value = 0, writable = true },

	[0x302] = { name = "medeleg", value = 0, writable = true },
	[0x303] = { name = "mideleg", value = 0, writable = true },
	[0x300] = { name = "mstatus", value = 0, writable = true },

	[0x301] = { name = "misa", value = 0x40141101, writable = false },

	[0x304] = { name = "mie", value = 0, writable = true },

	[0x305] = { name = "mtvec", value = 0x80000100, writable = true },

	[0x340] = { name = "mscratch", value = 0, writable = true },

	[0x341] = { name = "mepc", value = 0, writable = true },

	[0x342] = { name = "mcause", value = 0, writable = true },

	[0x343] = { name = "mtval", value = 0, writable = true },

	[0x344] = { name = "mip", value = 0, writable = true },

	[0xF11] = { name = "mvendorid", value = 0, writable = false },

	[0xF12] = { name = "marchid", value = 0, writable = false },

	[0xF13] = { name = "mimpid", value = 0, writable = false },

	[0xF14] = { name = "mhartid", value = 0, writable = false },
}
function CPU.new()
	local self = setmetatable({}, CPU)
	local bus = busmodule.new()
	local _instructionran = {}
	self.actualcsrregister = table.create(4096, 0)
	local SSTATUS_MASK = bit32.bor(
		bit32.lshift(1, 1), -- SIE
		bit32.lshift(1, 5), -- SPIE
		bit32.lshift(1, 8) -- SPP
	)
	local function initialisecsrregister()
		for k, csrdata: {
			name: string,
			value: number,
			writeable: boolean,
		} in csrregistersdata do
			self.actualcsrregister[k + 1] = csrdata.value
		end
	end
	initialisecsrregister()
	--#region
	local IR = 0
	local trapraised = false
	local pc = PCBASE
	local nextpc = PCBASE
	local cachehit = false
	local regs = table.create(32, 0)
	self.regs = regs
	local funct7 = 0
	local rd, rs1, rs2 = 0, 0, 0
	local immediate = 0
	local PrivilegeMode: number = PrivilegeModeEnum.M
	self.csrregister = setmetatable({}, {
		__index = function(_, key: number)
			local csrdata = csrregistersdata[key]

			if not csrdata then
				self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
				return false
			end
			if key == 0x100 then
				return band(self.actualcsrregister[0x300 + 1], SSTATUS_MASK)
			end
			return self.actualcsrregister[key + 1]
		end,

		__newindex = function(_, key: number, value: number)
			local csrdata = csrregistersdata[key]

			if not csrdata then
				self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
				return
			elseif not csrdata.writable then
				self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
				return
			end
			if key == 0x100 then
				local current = self.actualcsrregister[0x301]
				local newBits = band(value, SSTATUS_MASK)

				self.actualcsrregister[0x301] = bit32.bor(band(current, bit32.bnot(SSTATUS_MASK)), newBits)
				return
			end
			self.actualcsrregister[key + 1] = value
		end,
	})
	local function _mask32(value)
		return band(value, 0xFFFFFFFF)
	end

	local function _getRd()
		return band(bit32.rshift(IR, 7), 0x1F)
	end

	local function _getRs1()
		return band(bit32.rshift(IR, 15), 0x1F)
	end

	local function _getRs2()
		return band(bit32.rshift(IR, 20), 0x1F)
	end
	local function _getImmediate()
		local immediate = band(bit32.rshift(IR, 20), 0xFFF)

		if immediate >= 2048 then
			immediate -= 4096
		end

		return immediate
	end
	--WARNING MAKE SURE YOUR USING A B TYPED INSTRUCTION
	local function _getBImmediate()
		local imm12 = band(bit32.rshift(IR, 31), 0x1)
		local imm11 = band(bit32.rshift(IR, 7), 0x1)
		local imm10_5 = band(bit32.rshift(IR, 25), 0x3F)
		local imm4_1 = band(bit32.rshift(IR, 8), 0xF)

		local immediate = bit32.lshift(imm12, 12)
			+ bit32.lshift(imm11, 11)
			+ bit32.lshift(imm10_5, 5)
			+ bit32.lshift(imm4_1, 1)

		if imm12 == 1 then
			immediate -= 8192
		end

		return immediate
	end
	--WARNING MAKE SURE YOUR USING A S TYPE INSTRUCTION
	local function _getSImmediate()
		local upper = band(bit32.rshift(IR, 25), 0x7F)
		local lower = band(bit32.rshift(IR, 7), 0x1F)

		local immediate = bit32.bor(bit32.lshift(upper, 5), lower)

		if immediate >= 2048 then
			immediate -= 4096
		end

		return immediate
	end
	local function _getUImmediate()
		return band(IR, 0xFFFFF000)
	end
	local function _getJImmediate()
		local imm20 = band(bit32.rshift(IR, 31), 0x1)
		local imm10_1 = band(bit32.rshift(IR, 21), 0x3FF)
		local imm11 = band(bit32.rshift(IR, 20), 0x1)
		local imm19_12 = band(bit32.rshift(IR, 12), 0xFF)

		local immediate = bit32.lshift(imm20, 20)
			+ bit32.lshift(imm19_12, 12)
			+ bit32.lshift(imm11, 11)
			+ bit32.lshift(imm10_1, 1)

		if imm20 == 1 then
			immediate -= 0x200000
		end

		return immediate
	end
	local function GetCSRImmediate()
		return band(bit32.rshift(IR, 15), 0x1F)
	end
	local function toUnsigned(value)
		return band(value, 0xFFFFFFFF)
	end

	local function toSigned(value)
		value = toUnsigned(value)

		if value >= 0x80000000 then
			return value - 0x100000000
		end

		return value
	end
	local function unsigned32(value)
		return band(value, 0xFFFFFFFF)
	end

	local function signed32(value)
		value = unsigned32(value)

		if value >= 0x80000000 then
			return value - 0x100000000
		end

		return value
	end
	local function MUL(self, rd, rs1, rs2)
		local a = unsigned32(regs[rs1])
		local b = unsigned32(regs[rs2])

		local a0 = band(a, 0xFFFF)
		local a1 = bit32.rshift(a, 16)

		local b0 = band(b, 0xFFFF)
		local b1 = bit32.rshift(b, 16)

		local p0 = a0 * b0
		local p1 = a0 * b1 + a1 * b0

		regs[rd] = unsigned32(p0 + band(p1, 0xFFFF) * 65536)
	end
	local function mulHighUnsigned(a, b)
		a = unsigned32(a)
		b = unsigned32(b)

		local a0 = band(a, 0xFFFF)
		local a1 = bit32.rshift(a, 16)
		local b0 = band(b, 0xFFFF)
		local b1 = bit32.rshift(b, 16)

		local p0 = a0 * b0
		local p1 = a0 * b1 + a1 * b0 + math.floor(p0 / 65536) -- add the carry
		local p2 = a1 * b1

		return unsigned32(p2 + math.floor(p1 / 65536))
	end
	local function MULH()
		local a, b = regs[rs1], regs[rs2]
		local result = mulHighUnsigned(a, b)
		if a >= 0x80000000 then
			result -= b
		end
		if b >= 0x80000000 then
			result -= a
		end
		regs[rd] = unsigned32(result)
	end
	local function DIV()
		local a = signed32(regs[rs1])
		local b = signed32(regs[rs2])

		if b == 0 then
			regs[rd] = 0xFFFFFFFF
		elseif a == -2147483648 and b == -1 then
			regs[rd] = 0x80000000
		else
			local quotient = math.modf(a / b)
			regs[rd] = unsigned32(quotient)
		end
	end
	local function wrap32(value: number)
		return band(value, 0xFFFFFFFF)
	end
	local function GetCsrAddress()
		return band(bit32.rshift(IR, 20), 0xFFF)
	end

	local function busread(byteaccessed: number, signed: boolean)
		local address = band(regs[rs1] + immediate, 0xFFFFFFFF)

		--debugprint("LOAD:", string.format("0x%08X", address), "bytes:", byteaccessed)
		if address % byteaccessed ~= 0 then
			self:raisetrap(TrapCauseEnum.LoadAddressMisaligned, address)
			return
		end
		local result, trapoccured = bus:read(address, byteaccessed, signed)

		if trapoccured then
			self:raisetrap(TrapCauseEnum.LoadAccessFault, address)
		else
			regs[rd] = band(result, 0xFFFFFFFF)
		end
	end
	local function buswrite(byteaccessed: number, signed: boolean)
		local address = regs[rs1] + immediate
		if address % byteaccessed ~= 0 then
			self:raisetrap(TrapCauseEnum.StoreAddressMisaligned, address)
			return
		end
		--address, byteaccessed, signed
		local trapoccured = bus:write(address, byteaccessed, band(regs[rs2], bytetomask[byteaccessed]), signed)
		if trapoccured then
			self:raisetrap(TrapCauseEnum.StoreAccessFault, address)
		end
	end
	local function checkcsrwriteprivilege()
		local csraddress = GetCsrAddress()
		local requiredprivilege = band(bit32.rshift(csraddress, 8), 0x3)

		if PrivilegeMode < requiredprivilege then
			self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
			return true
		end
		return false
	end
	local function checkcsrreadprivilege()
		local csraddress = GetCsrAddress()
		local csrData = csrregistersdata[csraddress]

		if not csrData then
			self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
			return true
		end

		-- Check minimum privilege
		local requiredPrivilege = band(bit32.rshift(csraddress, 8), 0x3)

		if PrivilegeMode < requiredPrivilege then
			self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
			return true
		end

		return false
	end
	local reservation = nil

	local function ramOffset(address, store)
		if address % 4 ~= 0 then
			self:raisetrap(
				store and TrapCauseEnum.StoreAddressMisaligned or TrapCauseEnum.LoadAddressMisaligned,
				address
			)
			return nil
		end
		local offset = address - 0x80000000
		if offset < 0 or offset > RAM_SIZE - 4 then
			self:raisetrap(store and TrapCauseEnum.StoreAccessFault or TrapCauseEnum.LoadAccessFault, address)
			return nil
		end
		return offset
	end

	local function amo(combine)
		local address = regs[rs1]
		local offset = ramOffset(address, true)
		if not offset then
			return
		end
		local old = readu32(storage, offset)
		writeu32(storage, offset, combine(old, regs[rs2]))
		regs[rd] = old
	end

	local function LRW()
		local address = regs[rs1]
		local offset = ramOffset(address, false)
		if not offset then
			return
		end
		regs[rd] = readu32(storage, offset)
		reservation = address
	end

	local function SCW()
		local address = regs[rs1]
		local offset = ramOffset(address, true)
		if not offset then
			return
		end
		if reservation == address then
			writeu32(storage, offset, regs[rs2])
			regs[rd] = 0
		else
			regs[rd] = 1
		end
		reservation = nil
	end
	--checkcsrreadprivilege()
	--#endregion
	local opcodes = {
		[0x03] = { --Load and write
			type = "I",
			instruction = {
				[0x0] = function()
					--LB
					busread(1, true)
					--debugprint(regs[rd], "LB")
				end,
				[0x1] = function()
					--lh - load 2 bytes
					busread(2, true)
					--debugprint(regs[rd], "LH")
				end,
				[0x2] = function()
					--Lw
					local offset = band(regs[rs1] + immediate, 0xFFFFFFFF) - 0x80000000
					if offset >= 0 and offset <= RAM_SIZE - 4 then
						regs[rd] = readu32(storage, offset)
					else
						busread(4, true)
					end
					--debugprint(regs[rd], "LW")
				end,
				[0x4] = function()
					-- LBU 1 byte zero extend
					local offset = band(regs[rs1] + immediate, 0xFFFFFFFF) - 0x80000000
					if offset >= 0 and offset <= RAM_SIZE - 1 then
						regs[rd] = readu8(storage, offset)
					else
						busread(1, false)
					end
					--debugprint(regs[rd], "LBU")
				end,
				[0x5] = function()
					-- LHU
					busread(2, false)
					--debugprint(regs[rd], "LHU")
				end,
			},
		},
		[0x13] = {
			type = "I",
			instruction = {
				[0x0] = function()
					--addi
					--dest
					--source1

					--debugprint("ADDI", "rd", rd, "rs1", rs1, "rs1 value", regs[rs1], "imm", immediate)
					regs[rd] = wrap32(regs[rs1] + immediate)
				end,
				[0x1] = function()
					--slli

					local shamt = band(bit32.rshift(IR, 20), 0x1F)

					regs[rd] = bit32.lshift(toUnsigned(regs[rs1]), shamt)
				end,
				[0x2] = function()
					regs[rd] = toSigned(regs[rs1]) < immediate and 1 or 0
				end,
				[0x3] = function()
					regs[rd] = toUnsigned(regs[rs1]) < toUnsigned(immediate) and 1 or 0
				end,
				[0x4] = function()
					--dest
					--source1

					regs[rd] = bit32.bxor(regs[rs1], immediate)
				end,
				[0x5] = function()
					if funct7 == 0x00 then
						local shamt = band(bit32.rshift(IR, 20), 0x1F)

						regs[rd] = bit32.rshift(toUnsigned(regs[rs1]), shamt)
					elseif funct7 == 0x20 then
						local shamt = band(bit32.rshift(IR, 20), 0x1F)

						regs[rd] = bit32.arshift(regs[rs1], shamt)
					else
						warn("Unkown instruction")
					end
				end,
				[0x6] = function()
					--dest
					--source1

					regs[rd] = bit32.bor(regs[rs1], immediate)
				end,
				[0x7] = function()
					--dest
					--source1

					regs[rd] = band(regs[rs1], immediate)
				end,
			},
		},
		[0x2F] = {
			type = "A",
			instruction = {
				[0x2] = {
					[0x02] = LRW,
					[0x03] = SCW,
					[0x01] = function()
						amo(function(_, b)
							return b
						end)
					end, -- amoswap
					[0x00] = function()
						amo(function(a, b)
							return wrap32(a + b)
						end)
					end,
					[0x04] = function()
						amo(bit32.bxor)
					end,
					[0x0C] = function()
						amo(bit32.band)
					end,
					[0x08] = function()
						amo(bit32.bor)
					end,
					[0x10] = function()
						amo(function(a, b)
							return toSigned(a) < toSigned(b) and a or b
						end)
					end,
					[0x14] = function()
						amo(function(a, b)
							return toSigned(a) > toSigned(b) and a or b
						end)
					end,
					[0x18] = function()
						amo(function(a, b)
							return a < b and a or b
						end)
					end,
					[0x1C] = function()
						amo(function(a, b)
							return a > b and a or b
						end)
					end,
				},
			},
		},
		[0x73] = {
			type = "I",
			instruction = {
				[0x0] = function()
					--SYSTEM
					--Decodes again for funct12
					local funct12 = band(bit32.rshift(IR, 20), 0xFFF)
					local funct12instructions = {
						[0x0] = function()
							if not self.HaltOnEcall then
								self:raisetrap(8 + PrivilegeMode, 0) -- U=8, S=9, M=11
								return
							end
							debugprint("Halting")
							for x = 0, 31 do
								print("x" .. x .. " =", regs[x])
							end
							print("ECALL REACHED!")
							print("PC:", string.format("0x%08X", pc))
							print("RA:", string.format("0x%08X", regs[1]))
							print("SP:", string.format("0x%08X", regs[2]))
							print("IR:", string.format("0x%08X", IR))
							task.delay(4, function()
								Players.LocalPlayer:Kick("Program crashed")
							end)
							error("ecall halt")
						end,
						[0x302] = function()
							--mret
							if PrivilegeMode ~= PrivilegeModeEnum.M then
								self:raisetrap(TrapCauseEnum.IllegalInstruction, IR)
								return
							end
							nextpc = self.csrregister[0x341]
							local mstatus = self.csrregister[0x300]
							--mpp
							local mpp: number = band(mstatus, 0x1800)
							mpp = bit32.rshift(mpp, 11)
							PrivilegeMode = mpp
							--MPIE -> MIE
							if band(mstatus, 0b10000000) ~= 0 then
								mstatus = bit32.bor(mstatus, 0b1000)
							else
								mstatus = band(mstatus, bit32.bnot(0b1000))
							end
							--MPIE = 1
							mstatus = bit32.bor(mstatus, 0b10000000)
							--save mstatus
							self.csrregister[0x300] = mstatus
						end,
					}

					if funct12instructions[funct12] then
						funct12instructions[funct12]()
					else
						self:raisetrap(2, IR)
					end
				end,
				[0x1] = function()
					--CSRRW

					local csraddress = GetCsrAddress()

					if rd ~= 0 and checkcsrreadprivilege() then
						return
					end
					if checkcsrwriteprivilege() then
						return
					end
					--Read
					local oldValue = self.csrregister[csraddress]
					if oldValue == false or trapraised then
						return
					end
					local newValue = regs[rs1]
					--[[debugprint(
						"CSRRW:",
						"CSR",
						string.format("0x%03X", csraddress),
						"rs1 value",
						string.format("0x%08X", regs[rs1])
					)]]

					self.csrregister[csraddress] = newValue
					if trapraised then
						return
					end
					regs[rd] = oldValue
					--debugprint(string.format("CSR 0x%03X = 0x%08X", csraddress, self.csrregister[csraddress]))

					--debugprint("Stored mtvec:", string.format("0x%08X", self.csrregister[0x305]))
				end,
				[0x2] = function()
					--CSRRS
					if checkcsrreadprivilege() then
						return
					end

					local csraddress = GetCsrAddress()
					local old = self.csrregister[csraddress]
					if old == false or trapraised then
						return
					end
					local rs1val: number = regs[rs1]
					if rs1val ~= 0 then
						if checkcsrwriteprivilege() then
							return
						end
						self.csrregister[csraddress] = bit32.bor(old, rs1val)
						if trapraised then
							return
						end
					end
					regs[rd] = old
				end,
				[0x3] = function()
					--CSRRC
					if checkcsrreadprivilege() then
						return
					end

					local csraddress = GetCsrAddress()

					local old = self.csrregister[csraddress]
					if old == false or trapraised then
						return
					end
					local rs1val: number = regs[rs1]

					if rs1val ~= 0 then
						if checkcsrwriteprivilege() then
							return
						end

						self.csrregister[csraddress] = band(old, bit32.bnot(rs1val))
						if trapraised then
							return
						end
					end

					regs[rd] = old
				end,
				[0x5] = function()
					--CSRRWI

					local csraddress = GetCsrAddress()
					if rd ~= 0 and checkcsrreadprivilege() then
						return
					end
					if checkcsrwriteprivilege() then
						return
					end
					local immediate = GetCSRImmediate()
					local oldValue = self.csrregister[csraddress]
					if oldValue == false or trapraised then
						return
					end

					self.csrregister[csraddress] = immediate
					if trapraised then
						return
					end
					regs[rd] = oldValue
				end,
				[0x6] = function()
					--CSRRSI
					if checkcsrreadprivilege() then
						return
					end
					local immediate = GetCSRImmediate()

					local csraddress = GetCsrAddress()
					if immediate ~= 0 and checkcsrwriteprivilege() then
						return
					end
					local old = self.csrregister[csraddress]
					if old == false or trapraised then
						return
					end
					if immediate ~= 0 then
						self.csrregister[csraddress] = bit32.bor(old, immediate)
					end
					if trapraised then
						return
					end
					regs[rd] = old
				end,
				[0x7] = function()
					--CSRRCI
					if checkcsrreadprivilege() then
						return
					end
					local immediate = GetCSRImmediate()

					local csraddress = GetCsrAddress()
					local old = self.csrregister[csraddress]
					if old == false or trapraised then
						return
					end

					if immediate ~= 0 then
						if checkcsrwriteprivilege() then
							return
						end
						self.csrregister[csraddress] = band(old, bit32.bnot(immediate))
					end
					if trapraised then
						return
					end
					regs[rd] = old
				end,
			},
		},
		[0x0F] = {
			type = "I",
			instruction = {
				[0x0] = function() end,
			},
		},
		[0x33] = {
			type = "R",
			instruction = {
				[0] = { --funct3
					[0x00] = function()
						--add

						regs[rd] = wrap32(regs[rs1] + regs[rs2])
						--debugprint(regs[rd], rd, rs1)
					end,
					[0x20] = function()
						regs[rd] = wrap32(regs[rs1] - regs[rs2])
						--debugprint(regs[rd], rd, rs1)
					end,
					[0x01] = function()
						MUL(self, rd, rs1, rs2)
					end,
				},
				[0x7] = {
					[0x00] = function()
						regs[rd] = band(regs[rs1], regs[rs2])
						--debugprint(regs[rd], rd, rs1)
					end,
					[0x01] = function()
						local a = unsigned32(regs[rs1])
						local b = unsigned32(regs[rs2])

						if b == 0 then
							regs[rd] = a
						else
							regs[rd] = a % b
						end
					end,
				},
				[0x6] = {
					[0x00] = function()
						regs[rd] = bit32.bor(regs[rs1], regs[rs2])
						--debugprint(regs[rd], rd, rs1)
					end,
					[0x01] = function()
						local a = signed32(regs[rs1])
						local b = signed32(regs[rs2])

						if b == 0 then
							regs[rd] = unsigned32(a)
						elseif a == -2147483648 and b == -1 then
							regs[rd] = 0
						else
							local quotient = math.modf(a / b)
							regs[rd] = unsigned32(a - quotient * b)
						end
					end,
				},
				[0x4] = {
					[0x00] = function()
						regs[rd] = bit32.bxor(regs[rs1], regs[rs2])
						--debugprint(regs[rd], rd, rs1)
					end,
					[0x01] = DIV,
				},
				[0x1] = { --sll
					[0x00] = function()
						local amount = band(regs[rs2], 0x1F)
						regs[rd] = bit32.lshift(regs[rs1], amount)
					end,
					[0x01] = MULH,
				},
				[0x5] = {
					[0x00] = function()
						local amount = band(regs[rs2], 0x1F)
						regs[rd] = bit32.rshift(regs[rs1], amount)
					end,
					[0x20] = function()
						local value = regs[rs1]
						local amount = band(regs[rs2], 0x1F)

						regs[rd] = bit32.arshift(value, amount)
					end,
					[0x01] = function()
						local a = unsigned32(regs[rs1])
						local b = unsigned32(regs[rs2])

						if b == 0 then
							regs[rd] = 0xFFFFFFFF
						else
							regs[rd] = math.floor(a / b)
						end
					end,
				},
				[0x2] = {
					[0x00] = function()
						regs[rd] = toSigned(regs[rs1]) < toSigned(regs[rs2]) and 1 or 0
					end,
					[0x01] = function()
						local a = unsigned32(regs[rs1])
						local b = unsigned32(regs[rs2])

						local result = mulHighUnsigned(a, b)

						if signed32(a) < 0 then
							result -= b
						end

						regs[rd] = unsigned32(result)
					end,
				},
				[0x3] = {
					[0x00] = function()
						regs[rd] = toUnsigned(regs[rs1]) < toUnsigned(regs[rs2]) and 1 or 0
					end,
					[0x01] = function()
						--MULHU

						local a = unsigned32(regs[rs1])
						local b = unsigned32(regs[rs2])

						regs[rd] = mulHighUnsigned(a, b)
					end,
				},
			},
		},
		[0x23] = {
			type = "S",
			instruction = {
				[0x0] = function()
					--SB
					local off = band(regs[rs1] + immediate, 0xFFFFFFFF) - 0x80000000
					if off >= 0 and off <= RAM_SIZE - 1 then
						writeu8(storage, off, band(regs[rs2], 0xFF))
					else
						buswrite(1, false)
					end
				end,
				[0x1] = function()
					--SH
					buswrite(2, false)
				end,
				[0x2] = function() -- SW
					local offset = band(regs[rs1] + immediate, 0xFFFFFFFF) - 0x80000000
					if offset >= 0 and offset <= RAM_SIZE - 4 then
						writeu32(storage, offset, regs[rs2])
					else
						buswrite(4, false)
					end
				end,
			},
		},
		[0x63] = {
			type = "B",
			instruction = {
				[0x0] = function()
					--BEQ

					if regs[rs1] == regs[rs2] then
						nextpc = pc + immediate
					end
				end,
				[0x1] = function()
					--BNE

					if regs[rs1] ~= regs[rs2] then
						nextpc = pc + immediate
					end
				end,
				[0x4] = function()
					--blt

					if toSigned(regs[rs1]) < toSigned(regs[rs2]) then
						nextpc = pc + immediate
					end
				end,
				[0x5] = function()
					--bge

					if toSigned(regs[rs1]) >= toSigned(regs[rs2]) then
						nextpc = pc + immediate
					end
				end,
				[0x6] = function()
					--bltu

					if toUnsigned(regs[rs1]) < toUnsigned(regs[rs2]) then
						nextpc = pc + immediate
					end
				end,
				[0x7] = function()
					--bgeu

					if toUnsigned(regs[rs1]) >= toUnsigned(regs[rs2]) then
						nextpc = pc + immediate
					end
				end,
			},
		},
		[0x37] = {
			type = "U",
			instruction = function()
				regs[rd] = immediate
			end,
		},
		[0x17] = {
			type = "U",
			instruction = function()
				regs[rd] = wrap32(pc + immediate)
			end,
		},
		[0x6F] = {
			type = "J",
			instruction = function() --JAL
				regs[rd] = wrap32(pc + 4)
				nextpc = pc + immediate
			end,
		},
		[0x67] = {
			type = "I",
			instruction = {
				--jalr
				[0x0] = function()
					local target = band(regs[rs1] + immediate, 0xFFFFFFFE)
					regs[rd] = wrap32(pc + 4)
					nextpc = target
				end,
			},
		},
	}

	regs[0] = 0
	IR = 0 -- instruction register

	self.trapHandler = PCBASE + 0x100
	self.instructionisalignedtrap = false
	trapraised = false
	local instructioncache = table.create(262144)
	local rdcache = table.create(262144)
	local rs1cache = table.create(262144)
	local rs2cache = table.create(262144)
	local ircache = table.create(262144)
	local funct7cache = table.create(262144)
	local immediatecache = table.create(262144)
	--debugprint("Trap handler:", string.format("0x%08X", self.trapHandler))
	local idx = 0
	local function fetch()
		trapraised = false
		pc = nextpc
		idx = bit32.rshift(pc - PCBASE, 2) + 1
		local c = instructioncache[idx]
		if c then
			cachehit = true
			IR = ircache[idx]
			--[[if instructioncounter[IR] then
				instructioncounter[IR] += 1
			else
				instructioncounter[IR] = 0
			end]]
			rd, rs1, rs2 = rdcache[idx], rs1cache[idx], rs2cache[idx]
			funct7 = funct7cache[idx]
			nextpc = pc + 4
			immediate = immediatecache[idx]
			c()
			return true
		end
		local instruction, trap = bus:read(pc, 4, false)
		if trap or instruction == nil then
			trapraised = true
			return false
		end

		IR = instruction
		--[[if instructioncounter[IR] then
			instructioncounter[IR] += 1
		else
			instructioncounter[IR] = 0
		end]]
		nextpc = pc + 4
		return true
	end

	local function decodeandexecute()
		if instructioncache[idx] then
			return
		end
		local ir = IR
		local instruction = IR

		--local opcode = band(instruction, 0x7F)
		rd = band(instruction, 0xF80) / 0x80
		rs1 = band(instruction, 0xF8000) / 0x8000
		rs2 = band(instruction, 0x1F00000) / 0x100000

		--local funct3 = band(instruction, 0x7000) / 0x1000
		funct7 = band(instruction, 0xFE000000) / 0x2000000
		local opcode = band(ir, 0x7F)
		local op = opcodes[opcode]
		if not op then
			self:raisetrap(TrapCauseEnum.IllegalInstruction, ir)
			return
		end

		local t = op.type
		local handler
		if t == "R" then
			local row = op.instruction[band(bit32.rshift(ir, 12), 0x7)]
			handler = row and row[bit32.rshift(ir, 25)]
		elseif t == "U" or t == "J" then
			if t == "U" then
				immediate = band(IR, 0xFFFFF000)
			else
				local imm20 = band(bit32.rshift(IR, 31), 0x1)
				local imm10_1 = band(bit32.rshift(IR, 21), 0x3FF)
				local imm11 = band(bit32.rshift(IR, 20), 0x1)
				local imm19_12 = band(bit32.rshift(IR, 12), 0xFF)

				immediate = bit32.lshift(imm20, 20)
					+ bit32.lshift(imm19_12, 12)
					+ bit32.lshift(imm11, 11)
					+ bit32.lshift(imm10_1, 1)

				if imm20 == 1 then
					immediate -= 0x200000
				end
			end
			handler = op.instruction
		elseif t == "A" then
			local row = op.instruction[band(bit32.rshift(ir, 12), 0x7)]
			handler = row and row[bit32.rshift(ir, 27)]
		else -- I, S, B
			handler = op.instruction[band(bit32.rshift(ir, 12), 0x7)]
			-- immediate precode I
			if t == "I" then
				immediate = band(bit32.rshift(IR, 20), 0xFFF)

				if immediate >= 2048 then
					immediate -= 4096
				end
			elseif t == "B" then
				local imm12 = band(bit32.rshift(IR, 31), 0x1)
				local imm11 = band(bit32.rshift(IR, 7), 0x1)
				local imm10_5 = band(bit32.rshift(IR, 25), 0x3F)
				local imm4_1 = band(bit32.rshift(IR, 8), 0xF)

				immediate = bit32.lshift(imm12, 12)
					+ bit32.lshift(imm11, 11)
					+ bit32.lshift(imm10_5, 5)
					+ bit32.lshift(imm4_1, 1)

				if imm12 == 1 then
					immediate -= 8192
				end
			else
				--S
				local upper = band(bit32.rshift(IR, 25), 0x7F)
				local lower = band(bit32.rshift(IR, 7), 0x1F)

				immediate = bit32.bor(bit32.lshift(upper, 5), lower)

				if immediate >= 2048 then
					immediate -= 4096
				end
			end
		end

		if not handler then
			self:raisetrap(TrapCauseEnum.IllegalInstruction, ir)
			return
		end
		handler()
		instructioncache[idx] = handler
		rdcache[idx] = rd
		rs1cache[idx] = rs1
		rs2cache[idx] = rs2
		ircache[idx] = ir
		funct7cache[idx] = funct7
		immediatecache[idx] = immediate

		if band(nextpc, 3) ~= 0 then
			warn("Instruction misaligned")
			self:raisetrap(TrapCauseEnum.InstructionAddressMisaligned, pc)
		end
	end
	function self.step()
		if not fetch() then
			return
		end
		decodeandexecute()
		regs[0] = 0
	end
	function self.run()
		--[[local function checkTrap(cpu, expectedCause, expectedValue)
			local actualCause = cpu.csrregister[0x342] -- mcause
			local actualValue = cpu.csrregister[0x343] -- mtval

			--debugprint("Expected mcause:", expectedCause)
			--debugprint("Actual mcause:", actualCause)

			--debugprint(string.format("Expected mtval: 0x%08X", expectedValue))
			--debugprint(string.format("Actual mtval:   0x%08X", actualValue))

			if cpu.trapRaised and actualCause == expectedCause and actualValue == expectedValue then
				debugprint("TEST PASSED")
			else
				warn("TEST FAILED")
			end
		end]]
		local totalInstr = 0
		local totalTime = 0
		local lastReport = os.clock()
		while true do
			local t = os.clock()

			while os.clock() - t < 00.018 do
				for _ = 1, 500 do
					if not fetch() then
						warn("Fetching error")
						break
					end
					if cachehit then
						cachehit = false
					else
						decodeandexecute()
					end

					regs[0] = 0
					if trapraised then
						--checkTrap(self, 4, 0x80000001)
						break
					end
				end
				totalInstr += 500
			end

			totalTime += os.clock() - t

			local now = os.clock()
			if now - lastReport >= 2 then
				print(string.format("%.2f M instr/s", totalInstr / totalTime / 1e6))
				totalInstr, totalTime, lastReport = 0, 0, now
			end

			task.wait()
		end

		warn("Ran through the functions")
	end
	function self:raisetrap(cause: number, value: number)
		trapraised = true
		local csr = self.actualcsrregister
		local priv = PrivilegeMode
		local ms = csr[0x300 + 1]
		if priv <= 1 and band(bit32.rshift(csr[0x302 + 1], cause), 1) == 1 then
			-- trap into S-mode
			csr[0x141 + 1] = pc -- sepc
			csr[0x142 + 1] = cause -- scause
			csr[0x143 + 1] = value -- stval
			local sie = band(bit32.rshift(ms, 1), 1)
			ms = band(ms, bit32.bnot(0x122)) -- clear SIE, SPIE, SPP
			ms = bit32.bor(ms, bit32.lshift(sie, 5), bit32.lshift(priv, 8))
			csr[0x300 + 1] = ms
			PrivilegeMode = 1
			nextpc = band(csr[0x105 + 1], 0xFFFFFFFC) -- stvec
		else
			-- trap into M-mode
			csr[0x341 + 1] = pc -- mepc
			csr[0x342 + 1] = cause -- mcause
			csr[0x343 + 1] = value -- mtval
			local mie = band(bit32.rshift(ms, 3), 1)
			ms = band(ms, bit32.bnot(0x1888)) -- clear MIE, MPIE, MPP
			ms = bit32.bor(ms, bit32.lshift(mie, 7), bit32.lshift(priv, 11))
			csr[0x300 + 1] = ms
			PrivilegeMode = 3
			nextpc = band(csr[0x305 + 1], 0xFFFFFFFC) -- mtvec
		end
	end
	function self:test()
		debugprint("BEFORE TRAP")
		debugprint("Privilege:", PrivilegeMode)
		debugprint("mstatus:", string.format("0x%08X", self.csrregister[0x300]))

		self:raisetrap(11, 0)

		debugprint("AFTER TRAP")
		debugprint("Privilege:", PrivilegeMode)
		debugprint("mstatus:", string.format("0x%08X", self.csrregister[0x300]))
		debugprint("mepc:", string.format("0x%08X", self.csrregister[0x341]))
		debugprint("mcause:", self.csrregister[0x342])
		debugprint("mtval:", self.csrregister[0x343])
	end
	return self
end
function CPU.OnLoad()
	--	debugprint("start")
	loader.loadChunks(script.Parent.Parent.Parent.Programs.doom.wadchunks, 0x80800000)
	local WAD_SIZE = 29102220
	local offset = 0x80800000 - memory.BASE
	local sum = 0
	for i = 0, WAD_SIZE - 1 do
		sum += buffer.readu8(memory.storage, offset + i)
	end
	print("wad sum", sum % 4294967296)
	print("wad magic", buffer.readstring(memory.storage, offset, 4))
	if true then
		--0x00000073 - halt
		--Load program
		print(`Program size {#program} lines`)
		if not LOADDOOM then
			for i, instruction in ipairs(program) do
				local address = PCBASE + (i - 1) * 4
				memory.write(address, 4, instruction, false)
			end
			print("Program loaded")
		else
			local program = loadprogramchunks.Load()
			local programSize = buffer.len(program)

			assert(programSize % 4 == 0, "Program size is not word-aligned")
			--load doom program
			for instruction_offset = 0, programSize - 1, 4 do
				local instruction = buffer.readu32(program, instruction_offset)
				local address = PCBASE + instruction_offset
				memory.write(address, 4, instruction, false)
			end

			print("Program loaded:", programSize, "bytes")
		end
		local value = memory.read(PCBASE, 4, false)
		debugprint("RAM first instruction:", string.format("0x%08X", value))
		--memory.write(12 + PCBASE, 4, 0x00000073, false) -- ECALL
		local cpu = CPU.new()
		save.LoadSave()
		cpu:run()
	end
	return
end
return CPU
