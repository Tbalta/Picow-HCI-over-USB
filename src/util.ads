with USB.Device.Serial;
with USB.Device.Bluetooth;
with USB.Device;
with USB;
with System;
with HAL;
with Ada.Interrupts;
with Ada.Interrupts.Names;
with Interfaces;
package Util is
   pragma Elaborate_Body;

   protected USB_Status is
      procedure Set_Connected (Value : Boolean);
      entry Wait_Connected;
   private
      Connected : Boolean := False;
   end USB_Status;

   protected USB_Access
      with Interrupt_Priority => System.Interrupt_Priority'Last
   is
      procedure Read_BT (Data : System.Address; Len : in out HAL.UInt32);
      procedure Write_BT (Data : System.Address; Len : in out HAL.UInt32);
      procedure Write_Serial (Data : String; Len : out HAL.UInt32);
      procedure Read_Serial (Data : out String; Len : out HAL.UInt32);
      function Is_Serial_Connected return Boolean;
      function Is_Connected return Boolean;
   private
      procedure Handler
         with Attach_Handler => Ada.Interrupts.Names.USBCTRL_Interrupt_CPU_1;
   end USB_Access;

   procedure Print (Message : String);
   procedure Init_USB_Stack;

   USB_Serial :
     aliased USB.Device.Serial.Default_Serial_Class
               (TX_Buffer_Size => 64, RX_Buffer_Size => 64);
   BT_USB_Serial :
   aliased USB.Device.Serial.Default_Serial_Class
            (TX_Buffer_Size => 2048,
               RX_Buffer_Size => 2048);

   Bluetooth_Class : aliased USB.Device.Bluetooth.Bluetooth_Class;

   USB_Stack  : USB.Device.USB_Device_Stack (Max_Classes => 2);

   Log_Failed : Interfaces.Unsigned_32 := 0;
end Util;
